#include "PluginProcessor.h"
#include "PluginEditor.h"

// -------------------------------------------------------------------------
// Phase 4.2: Expander compile-time constants
// -------------------------------------------------------------------------
namespace
{
    constexpr float THRESHOLD_DB = -50.0f;
    constexpr float RATIO        =   0.80f;
    constexpr float KNEE_DB      =   1.0f;
    constexpr float MAKEUP_GAIN  =   0.3162f;  // -10.0 dB linear
}

juce::AudioProcessorValueTreeState::ParameterLayout CUTAudioProcessor::createParameterLayout()
{
    juce::AudioProcessorValueTreeState::ParameterLayout layout;

    // CUT - Float parameter (dry/wet blend, 0.0 = fully dry, 1.0 = fully processed)
    layout.add(std::make_unique<juce::AudioParameterFloat>(
        juce::ParameterID { "CUT", 1 },
        "CUT",
        juce::NormalisableRange<float>(0.0f, 1.0f, 0.01f, 1.0f),
        0.5f
    ));

    return layout;
}

CUTAudioProcessor::CUTAudioProcessor()
    : AudioProcessor(BusesProperties()
                        .withInput("Input", juce::AudioChannelSet::stereo(), true)
                        .withOutput("Output", juce::AudioChannelSet::stereo(), true))
    , parameters(*this, nullptr, "Parameters", createParameterLayout())
{
}

CUTAudioProcessor::~CUTAudioProcessor()
{
}

void CUTAudioProcessor::prepareToPlay(double sampleRate, int samplesPerBlock)
{
    juce::dsp::ProcessSpec spec;
    spec.sampleRate = sampleRate;
    spec.maximumBlockSize = static_cast<juce::uint32>(samplesPerBlock);
    spec.numChannels = static_cast<juce::uint32>(getTotalNumOutputChannels());

    // --- DryWetMixer ---
    dryWetMixer.prepare(spec);
    dryWetMixer.reset();

    // --- WaveShaper (tanh soft clipper) ---
    waveShaper.functionToUse = [](float x) { return std::tanh(x); };
    waveShaper.prepare(spec);
    waveShaper.reset();

    // --- Post-waveshaper gain: -1.0 dB ---
    postGain.setGainDecibels(-1.0f);
    postGain.prepare(spec);
    postGain.reset();

    // --- Tone filter: high-shelf at 20kHz, unity gain (Q = 0.7, gain = 1.0) ---
    *toneFilter.state = *juce::dsp::IIR::Coefficients<float>::makeHighShelf(
        sampleRate, 20000.0f, 0.7f, 1.0f);
    toneFilter.prepare(spec);
    toneFilter.reset();

    // --- SmoothedValue for CUT parameter ---
    // Smooth over ~20ms to prevent clicking during rapid automation
    smoothedCut.reset(sampleRate, 0.02);
    smoothedCut.setCurrentAndTargetValue(
        parameters.getRawParameterValue("CUT")->load());

    // --- Phase 4.2: release coefficient (declared here, used in Phase 4.2) ---
    releaseCoeff = std::exp(-1.0f / (static_cast<float>(sampleRate) * 0.098f));
    envelope = 0.0f;
}

void CUTAudioProcessor::releaseResources()
{
    envelope = 0.0f;
}

void CUTAudioProcessor::processBlock(juce::AudioBuffer<float>& buffer, juce::MidiBuffer& midiMessages)
{
    juce::ScopedNoDenormals noDenormals;
    juce::ignoreUnused(midiMessages);

    // Clear any unused output channels (real-time safe — no allocation)
    for (int i = getTotalNumInputChannels(); i < getTotalNumOutputChannels(); ++i)
        buffer.clear(i, 0, buffer.getNumSamples());

    // --- Read CUT parameter (atomic, real-time safe) ---
    const float cutValue = parameters.getRawParameterValue("CUT")->load();
    smoothedCut.setTargetValue(cutValue);

    // Build audio block from the buffer
    juce::dsp::AudioBlock<float> block(buffer);
    juce::dsp::ProcessContextReplacing<float> context(block);

    // -------------------------------------------------------------------------
    // Phase 4.1 Signal Flow:
    //   Input → DryWetMixer.pushDrySamples()
    //         → WaveShaper (tanh)
    //         → Gain (-1.0 dB)
    //         → Tone Filter (20kHz high-shelf)
    //         → DryWetMixer.setWetMixProportion + mixWetSamples()
    //         → Output
    // -------------------------------------------------------------------------

    // 1. Capture dry signal BEFORE any processing
    dryWetMixer.pushDrySamples(block);

    // 2. Soft clipper: tanh waveshaper (unity drive — subtle character)
    waveShaper.process(context);

    // 3. Post-overdrive attenuation: -1.0 dB (fixed)
    postGain.process(context);

    // 4. Tone filter: high-shelf at 20kHz (fixed, subtle air roll-off)
    toneFilter.process(context);

    // -------------------------------------------------------------------------
    // Phase 4.2: Downward Expander — per-sample peak detection + gain computer
    // -------------------------------------------------------------------------
    {
        const int numSamples  = buffer.getNumSamples();
        const int numChannels = buffer.getNumChannels();

        for (int sample = 0; sample < numSamples; ++sample)
        {
            // Peak detection (linked stereo — single envelope for both channels)
            float peakLevel = 0.0f;
            for (int ch = 0; ch < numChannels; ++ch)
                peakLevel = std::max(peakLevel, std::abs(block.getSample(ch, sample)));

            // Envelope follower: instant attack, exponential release
            if (peakLevel > envelope)
                envelope = peakLevel;           // instant attack (0 ms)
            else
                envelope = envelope * releaseCoeff; // ~98 ms exponential release

            envelope = std::max(envelope, 1e-10f);  // denormal protection

            // Gain computer (soft knee downward expansion)
            float levelDB  = juce::Decibels::gainToDecibels(envelope, -120.0f);
            float gainDB   = 0.0f;
            float halfKnee = KNEE_DB * 0.5f;

            if (levelDB <= THRESHOLD_DB - halfKnee)
            {
                // Below knee: full expansion
                gainDB = (RATIO - 1.0f) * (THRESHOLD_DB - levelDB);
            }
            else if (levelDB < THRESHOLD_DB + halfKnee)
            {
                // Soft knee transition region
                float kneeX = levelDB - THRESHOLD_DB + halfKnee;
                gainDB = (RATIO - 1.0f) * (kneeX * kneeX) / (2.0f * KNEE_DB);
            }
            // else: above threshold + knee — gainDB = 0.0f (no reduction)

            float expanderGain = juce::Decibels::decibelsToGain(gainDB);

            // Apply expander gain + makeup gain (-10 dB) + soft output clip (tanh)
            for (int ch = 0; ch < numChannels; ++ch)
            {
                float s = block.getSample(ch, sample) * expanderGain * MAKEUP_GAIN;
                s = std::tanh(s);  // soft output clip
                block.setSample(ch, sample, s);
            }
        }
    }
    // -------------------------------------------------------------------------

    // 5. Apply smoothed CUT value and blend dry + wet
    //    Use getNextValue() to advance the smoother one step per block
    //    (per-sample smoothing would require a sample loop — block-level is
    //    sufficient for 20ms ramp at typical block sizes)
    dryWetMixer.setWetMixProportion(smoothedCut.getNextValue());
    dryWetMixer.mixWetSamples(block);
}

juce::AudioProcessorEditor* CUTAudioProcessor::createEditor()
{
    return new CUTAudioProcessorEditor(*this);
}

void CUTAudioProcessor::getStateInformation(juce::MemoryBlock& destData)
{
    auto state = parameters.copyState();
    std::unique_ptr<juce::XmlElement> xml(state.createXml());
    copyXmlToBinary(*xml, destData);
}

void CUTAudioProcessor::setStateInformation(const void* data, int sizeInBytes)
{
    std::unique_ptr<juce::XmlElement> xmlState(getXmlFromBinary(data, sizeInBytes));

    if (xmlState != nullptr && xmlState->hasTagName(parameters.state.getType()))
        parameters.replaceState(juce::ValueTree::fromXml(*xmlState));
}

// Factory function
juce::AudioProcessor* JUCE_CALLTYPE createPluginFilter()
{
    return new CUTAudioProcessor();
}
