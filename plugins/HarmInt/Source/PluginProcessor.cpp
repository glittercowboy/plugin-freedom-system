#include "PluginProcessor.h"
#include "PluginEditor.h"

// =============================================================================
// Parameter layout — called once in constructor initialiser list
// Uses juce::ParameterID { "ID", 1 } format required by JUCE 8
// =============================================================================
juce::AudioProcessorValueTreeState::ParameterLayout
HarmIntAudioProcessor::createParameterLayout()
{
    juce::StringArray rootNotes  { "C", "C#", "D", "D#", "E", "F",
                                   "F#", "G", "G#", "A", "A#", "B" };

    juce::StringArray scaleNames { "Major", "Dorian", "Phrygian", "Lydian",
                                   "Mixolydian", "Natural Minor", "Locrian",
                                   "Harmonic Minor", "Melodic Minor",
                                   "Major Pentatonic", "Minor Pentatonic",
                                   "Blues", "Chromatic" };

    juce::StringArray intervals  { "3rd", "5th", "6th", "Octave" };

    std::vector<std::unique_ptr<juce::RangedAudioParameter>> params;

    // ROOT_NOTE — 12 chromatic pitch classes (C … B)
    params.push_back (std::make_unique<juce::AudioParameterChoice> (
        juce::ParameterID { "ROOT_NOTE",     1 }, "Root Note",     rootNotes,  0));

    // SCALE_TYPE — 13 scales including Chromatic bypass
    params.push_back (std::make_unique<juce::AudioParameterChoice> (
        juce::ParameterID { "SCALE_TYPE",    1 }, "Scale",         scaleNames, 0));

    // INTERVAL — diatonic interval for harmony voice
    params.push_back (std::make_unique<juce::AudioParameterChoice> (
        juce::ParameterID { "INTERVAL",      1 }, "Interval",      intervals,  0));

    // MIX — dry/wet blend (0 = dry only, 1 = wet only)
    params.push_back (std::make_unique<juce::AudioParameterFloat> (
        juce::ParameterID { "MIX",           1 }, "Mix",           0.0f, 1.0f, 0.5f));

    // HARMONY_LEVEL — output level of harmony voice only
    params.push_back (std::make_unique<juce::AudioParameterFloat> (
        juce::ParameterID { "HARMONY_LEVEL", 1 }, "Harmony Level", 0.0f, 1.0f, 0.8f));

    // MIDI_LEARN — enables MIDI note → ROOT_NOTE override
    params.push_back (std::make_unique<juce::AudioParameterBool> (
        juce::ParameterID { "MIDI_LEARN",    1 }, "MIDI Learn",    false));

    return { params.begin(), params.end() };
}

// =============================================================================
// Constructor
// =============================================================================
HarmIntAudioProcessor::HarmIntAudioProcessor()
    : juce::AudioProcessor (
#if !JucePlugin_IsMidiEffect
        BusesProperties()
            .withInput  ("Input",  juce::AudioChannelSet::stereo(), true)
            .withOutput ("Output", juce::AudioChannelSet::stereo(), true)
#endif
      ),
      apvts (*this, nullptr, "Parameters", createParameterLayout())
{
    // Cache typed parameter pointers for lock-free audio-thread access.
    // dynamic_cast is safe here because we created the parameters above.
    rootNoteParam     = dynamic_cast<juce::AudioParameterChoice*> (apvts.getParameter ("ROOT_NOTE"));
    scaleTypeParam    = dynamic_cast<juce::AudioParameterChoice*> (apvts.getParameter ("SCALE_TYPE"));
    intervalParam     = dynamic_cast<juce::AudioParameterChoice*> (apvts.getParameter ("INTERVAL"));
    mixParam          = dynamic_cast<juce::AudioParameterFloat*>  (apvts.getParameter ("MIX"));
    harmonyLevelParam = dynamic_cast<juce::AudioParameterFloat*>  (apvts.getParameter ("HARMONY_LEVEL"));
    midiLearnParam    = dynamic_cast<juce::AudioParameterBool*>   (apvts.getParameter ("MIDI_LEARN"));

    // These assertions fire in Debug builds if any ID is misspelled
    jassert (rootNoteParam     != nullptr);
    jassert (scaleTypeParam    != nullptr);
    jassert (intervalParam     != nullptr);
    jassert (mixParam          != nullptr);
    jassert (harmonyLevelParam != nullptr);
    jassert (midiLearnParam    != nullptr);
}

// =============================================================================
// Lifecycle
// =============================================================================
void HarmIntAudioProcessor::prepareToPlay (double sampleRate, int samplesPerBlock)
{
    juce::dsp::ProcessSpec spec;
    spec.sampleRate       = sampleRate;
    spec.maximumBlockSize = static_cast<juce::uint32> (samplesPerBlock);
    spec.numChannels      = static_cast<juce::uint32> (getTotalNumOutputChannels());

    dryWetMixer.prepare (spec);
    harmonyGain.prepare (spec);

    // Report phase-vocoder latency to host for automatic delay compensation
    setLatencySamples (1536);

    // Seed with current parameter values so first block isn't silent
    dryWetMixer.setWetMixProportion (mixParam->get());
    harmonyGain.setGainLinear (harmonyLevelParam->get());

    // Phase 3.2 — prepare YIN pitch detector
    yinDetector.prepare (sampleRate);
    yinDetector.reset();

    // Pre-allocate harmony buffer (Phase 3.3 Phase Vocoder writes into this)
    harmonyBuffer.setSize (getTotalNumOutputChannels(), samplesPerBlock);
    harmonyBuffer.clear();
}

void HarmIntAudioProcessor::releaseResources()
{
    dryWetMixer.reset();
    harmonyGain.reset();

    // Phase 3.2 — reset YIN state and free harmony buffer
    yinDetector.reset();
    harmonyBuffer.setSize (0, 0);
}

#if !JucePlugin_IsMidiEffect
bool HarmIntAudioProcessor::isBusesLayoutSupported (const BusesLayout& layouts) const
{
    const auto output = layouts.getMainOutputChannelSet();

    if (output != juce::AudioChannelSet::mono() &&
        output != juce::AudioChannelSet::stereo())
        return false;

    return output == layouts.getMainInputChannelSet();
}
#endif

// =============================================================================
// processBlock — Stage 1 implementation
//   • MIDI root-note override when MIDI_LEARN = on
//   • Audio passthrough via DryWetMixer + HarmonyGain scaffolding
//   • Stage 2 will replace passthrough with Phase Vocoder output
// =============================================================================
void HarmIntAudioProcessor::processBlock (juce::AudioBuffer<float>& buffer,
                                          juce::MidiBuffer&         midiMessages)
{
    juce::ScopedNoDenormals noDenormals;

    // -----------------------------------------------------------------
    // 1. MIDI root-note override
    //    When MIDI_LEARN is enabled, any note-on sets ROOT_NOTE to the
    //    incoming pitch class (note % 12).  setValueNotifyingHost() is
    //    safe to call from the audio thread in JUCE.
    // -----------------------------------------------------------------
    if (midiLearnParam->get())
    {
        for (const auto metadata : midiMessages)
        {
            const auto msg = metadata.getMessage();

            if (msg.isNoteOn())
            {
                const int pitchClass = msg.getNoteNumber() % 12;

                rootNoteParam->setValueNotifyingHost (
                    rootNoteParam->convertTo0to1 (static_cast<float> (pitchClass)));
            }
        }
    }

    // -----------------------------------------------------------------
    // 2. Clear any surplus output channels (mono-to-stereo safety)
    // -----------------------------------------------------------------
    for (int ch = getTotalNumInputChannels(); ch < getTotalNumOutputChannels(); ++ch)
        buffer.clear (ch, 0, buffer.getNumSamples());

    // -----------------------------------------------------------------
    // 3. Pitch detection + scale/interval computation  (Phase 3.2)
    //
    //    YIN analyses channel 0 (left / mono guitar signal).
    //    When a voiced frame is detected, the scale engine computes the
    //    diatonic target note and stores the pitch-shift ratio.
    //    When unvoiced the last valid ratio is held so there are no
    //    silent gaps during transients — Phase 3.3 reads currentPitchRatio
    //    to drive the Phase Vocoder.
    // -----------------------------------------------------------------
    {
        const float* inputData = buffer.getReadPointer (0);
        const PitchResult pitch = yinDetector.process (inputData, buffer.getNumSamples());

        if (pitch.isVoiced)
        {
            currentPitchRatio = scaleEngine.computePitchShiftRatio (
                pitch.midiNote,
                rootNoteParam ->getIndex(),
                scaleTypeParam->getIndex(),
                intervalParam ->getIndex());
        }
        // When unvoiced: hold lastResult (currentPitchRatio unchanged).
        // Phase 3.3 will apply currentPitchRatio inside the Phase Vocoder.
    }

    // -----------------------------------------------------------------
    // 4. DSP passthrough with DryWetMixer and HarmonyGain
    //    Signal chain (Phase 3.1/3.2 — no pitch shift yet):
    //      pushDrySamples  → store original signal
    //      harmonyGain     → scale "wet" signal by HARMONY_LEVEL
    //      mixWetSamples   → blend dry + wet according to MIX
    //
    //    Phase 3.3 will insert the Phase Vocoder between pushDrySamples
    //    and harmonyGain so the wet path carries the pitched signal.
    // -----------------------------------------------------------------
    juce::dsp::AudioBlock<float>            block   (buffer);
    juce::dsp::ProcessContextReplacing<float> context (block);

    // Update MIX parameter in the mixer (called every block — cheap)
    dryWetMixer.setWetMixProportion (mixParam->get());

    // Snapshot dry signal
    dryWetMixer.pushDrySamples (block);

    // Apply HARMONY_LEVEL to the wet (currently pass-through) signal
    harmonyGain.setGainLinear (harmonyLevelParam->get());
    harmonyGain.process (context);

    // Blend dry and wet
    dryWetMixer.mixWetSamples (block);
}

// =============================================================================
// Editor
// =============================================================================
juce::AudioProcessorEditor* HarmIntAudioProcessor::createEditor()
{
    return new HarmIntAudioProcessorEditor (*this);
}

bool HarmIntAudioProcessor::hasEditor() const { return true; }

// =============================================================================
// Plugin identity
// =============================================================================
const juce::String HarmIntAudioProcessor::getName() const { return JucePlugin_Name; }

bool HarmIntAudioProcessor::acceptsMidi()  const { return true;  }   // ← BUG FIX: was false
bool HarmIntAudioProcessor::producesMidi() const { return false; }
bool HarmIntAudioProcessor::isMidiEffect() const { return false; }

double HarmIntAudioProcessor::getTailLengthSeconds() const { return 0.0; }

// =============================================================================
// Programs (not used — single program)
// =============================================================================
int  HarmIntAudioProcessor::getNumPrograms()                              { return 1; }
int  HarmIntAudioProcessor::getCurrentProgram()                           { return 0; }
void HarmIntAudioProcessor::setCurrentProgram (int)                       {}
const juce::String HarmIntAudioProcessor::getProgramName (int)            { return {}; }
void HarmIntAudioProcessor::changeProgramName (int, const juce::String&)  {}

// =============================================================================
// State persistence — APVTS XML serialisation
// =============================================================================
void HarmIntAudioProcessor::getStateInformation (juce::MemoryBlock& destData)
{
    auto state = apvts.copyState();
    std::unique_ptr<juce::XmlElement> xml (state.createXml());
    copyXmlToBinary (*xml, destData);
}

void HarmIntAudioProcessor::setStateInformation (const void* data, int sizeInBytes)
{
    std::unique_ptr<juce::XmlElement> xmlState (getXmlFromBinary (data, sizeInBytes));

    if (xmlState != nullptr && xmlState->hasTagName (apvts.state.getType()))
        apvts.replaceState (juce::ValueTree::fromXml (*xmlState));
}

// =============================================================================
// Factory function — required by JUCE plugin infrastructure
// =============================================================================
juce::AudioProcessor* JUCE_CALLTYPE createPluginFilter()
{
    return new HarmIntAudioProcessor();
}
