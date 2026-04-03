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

    // Phase 3.3 — prepare Phase Vocoder pitch shifter
    pitchVocoder.prepare (sampleRate, samplesPerBlock);

    // Pre-allocate harmony buffer (Phase 3.3 Phase Vocoder writes into this)
    harmonyBuffer.setSize (getTotalNumOutputChannels(), samplesPerBlock);
    harmonyBuffer.clear();
}

void HarmIntAudioProcessor::releaseResources()
{
    dryWetMixer.reset();
    harmonyGain.reset();

    // Phase 3.2 — reset YIN state
    yinDetector.reset();

    // Phase 3.3 — reset Phase Vocoder state
    pitchVocoder.reset();

    // Free harmony buffer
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
    //    silent gaps during transients.
    //
    //    NOTE: pitch is declared at function scope (not in a sub-block) so
    //    that pitch.isVoiced is accessible in the Phase Vocoder section below.
    // -----------------------------------------------------------------
    const PitchResult pitch = yinDetector.process (buffer.getReadPointer (0),
                                                   buffer.getNumSamples());
    if (pitch.isVoiced)
    {
        currentPitchRatio = scaleEngine.computePitchShiftRatio (
            pitch.midiNote,
            rootNoteParam ->getIndex(),
            scaleTypeParam->getIndex(),
            intervalParam ->getIndex());
    }
    // When unvoiced: hold last ratio (currentPitchRatio unchanged).

    // =================================================================
    // 4. Full signal chain  (Phase 3.3)
    //
    //    Flow:  dry capture
    //        →  Phase Vocoder (pitch shift channel 0 → harmonyBuffer)
    //        →  copy mono harmony to all channels
    //        →  copy harmony into main buffer (wet path)
    //        →  HarmonyGain (HARMONY_LEVEL)
    //        →  DryWetMixer blend (MIX)
    // =================================================================

    juce::dsp::AudioBlock<float> block (buffer);

    // Step 4a — capture the dry signal before modifying the buffer.
    dryWetMixer.setWetMixProportion (mixParam->get());
    dryWetMixer.pushDrySamples (block);

    // Step 4b — drive Phase Vocoder with the current pitch-shift ratio.
    //           When the signal is unvoiced we pass ratio=1.0 (unison),
    //           leaving the harmony voice tonally neutral until pitch
    //           re-locks.  currentPitchRatio holds the last voiced value
    //           so the transition back to pitch is smooth.
    pitchVocoder.setPitchRatio (pitch.isVoiced ? currentPitchRatio : 1.0f);

    // Step 4c — pitch-shift channel 0 into harmonyBuffer (mono).
    //           avoidReallocating=true: safe in real-time context; size was
    //           pre-allocated in prepareToPlay() and should always match.
    harmonyBuffer.setSize (buffer.getNumChannels(),
                           buffer.getNumSamples(),
                           /*keepContent*/   false,
                           /*clearExtra*/    false,
                           /*avoidRealloc*/  true);

    pitchVocoder.process (buffer.getReadPointer (0),
                          harmonyBuffer.getWritePointer (0),
                          buffer.getNumSamples());

    // Step 4d — copy mono harmony to all output channels.
    for (int ch = 1; ch < buffer.getNumChannels(); ++ch)
        harmonyBuffer.copyFrom (ch, 0,
                                harmonyBuffer, 0, 0,
                                buffer.getNumSamples());

    // Step 4e — replace main buffer content with the harmony signal (wet path).
    for (int ch = 0; ch < buffer.getNumChannels(); ++ch)
        buffer.copyFrom (ch, 0,
                         harmonyBuffer, ch, 0,
                         buffer.getNumSamples());

    // Step 4f — apply HARMONY_LEVEL gain to the wet signal.
    juce::dsp::AudioBlock<float>             wetBlock   (buffer);
    juce::dsp::ProcessContextReplacing<float> wetContext (wetBlock);
    harmonyGain.setGainLinear (harmonyLevelParam->get());
    harmonyGain.process (wetContext);

    // Step 4g — blend dry + wet according to MIX parameter.
    dryWetMixer.mixWetSamples (wetBlock);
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
