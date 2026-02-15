#include "PluginProcessor.h"
#include "PluginEditor.h"

//==============================================================================
// Parameter Layout
//==============================================================================

juce::AudioProcessorValueTreeState::ParameterLayout VocalFlowAudioProcessor::createParameterLayout()
{
    std::vector<std::unique_ptr<juce::RangedAudioParameter>> params;

    // Helper: all four VocalFlow parameters share the same range (0.0-1.0, linear, step 0.01)
    auto addMacroParam = [&](const char* id, const char* name, float defaultVal)
    {
        params.push_back(std::make_unique<juce::AudioParameterFloat>(
            juce::ParameterID { id, 1 },                              // JUCE 8 ParameterID format
            name,
            juce::NormalisableRange<float>(0.0f, 1.0f, 0.01f, 1.0f), // min, max, step, skew (linear)
            defaultVal
        ));
    };

    // SMOOTHE — Dynamic resonance suppressor macro (0.0 = bypassed, 1.0 = maximum correction)
    addMacroParam("SMOOTHE", "Smoothe",     0.3f);

    // UPCOMP — Upward compression macro (controls threshold, ratio, and makeup gain)
    addMacroParam("UPCOMP",  "Upward Comp", 0.3f);

    // DRIVE — Output gain + soft harmonic saturation (0.5 = unity gain)
    addMacroParam("DRIVE",   "Drive",       0.5f);

    // ROOM — Natural room reverb macro (0.0 = fully dry)
    addMacroParam("ROOM",    "Room",        0.2f);

    return { params.begin(), params.end() };
}

//==============================================================================
// Constructor / Destructor
//==============================================================================

VocalFlowAudioProcessor::VocalFlowAudioProcessor()
    : AudioProcessor(BusesProperties()
                        .withInput("Input",   juce::AudioChannelSet::stereo(), true)
                        .withOutput("Output", juce::AudioChannelSet::stereo(), true))
    , parameters(*this, nullptr, "Parameters", createParameterLayout())
{
}

VocalFlowAudioProcessor::~VocalFlowAudioProcessor()
{
}

//==============================================================================
// Preparation & Cleanup
//==============================================================================

void VocalFlowAudioProcessor::prepareToPlay(double sampleRate, int samplesPerBlock)
{
    //==========================================================================
    // Build ProcessSpec — used by all juce::dsp components
    //==========================================================================
    spec.sampleRate       = sampleRate;
    spec.maximumBlockSize = static_cast<juce::uint32>(samplesPerBlock);
    spec.numChannels      = static_cast<juce::uint32>(getTotalNumOutputChannels());

    //==========================================================================
    // Room Module — juce::dsp::Reverb + pre-delay + dry/wet mixer
    //==========================================================================

    // Prepare reverb (Pattern #17: ProcessSpec API, NOT setSampleRate/processMono)
    reverb.prepare(spec);
    reverb.reset();

    // Pre-delay line: max 25 ms headroom (ROOM maps 0–20 ms)
    int maxPreDelaySamples = static_cast<int>(0.025 * sampleRate); // 25 ms
    preDelay.prepare(spec);
    preDelay.reset();
    preDelay.setMaximumDelayInSamples(maxPreDelaySamples);

    // Dry/wet mixer — latency compensation set dynamically in processBlock
    // because pre-delay samples depend on the ROOM parameter value.
    // For prepareToPlay: use the default ROOM=0.2 latency estimate so the
    // mixer is ready before the first block arrives.
    float defaultRoom               = 0.2f;
    int   defaultPreDelaySamples    = static_cast<int>(defaultRoom * 20.0f / 1000.0f * sampleRate);
    dryWetMixer.prepare(spec);
    dryWetMixer.reset();
    dryWetMixer.setWetLatency(static_cast<float>(defaultPreDelaySamples));

    //==========================================================================
    // UpComp Module — attack/release coefficients
    // Formula: coeff = exp(-1 / (time_ms * 0.001 * sampleRate))
    //==========================================================================
    upcompAttackCoeff  = std::exp(-1.0f / (10.0f  * 0.001f * static_cast<float>(sampleRate)));
    upcompReleaseCoeff = std::exp(-1.0f / (100.0f * 0.001f * static_cast<float>(sampleRate)));

    // Reset envelope state for clean start
    upcompEnvelope   = 0.0f;
    upcompGainSmooth = 1.0f;

    //==========================================================================
    // Drive Module — 10 ms parameter smoothing coefficient
    // One-pole IIR: coeff = exp(-1 / (10ms * sampleRate))
    //==========================================================================
    driveSmoothing   = std::exp(-1.0f / (0.010f * static_cast<float>(sampleRate)));
    driveSmoothValue = parameters.getRawParameterValue("DRIVE")->load();
}

void VocalFlowAudioProcessor::releaseResources()
{
    // Reset DSP components to free any internal buffering
    reverb.reset();
    preDelay.reset();
    dryWetMixer.reset();
}

//==============================================================================
// Audio Processing — Stage 3 Phase 4.1
// Signal chain: SMOOTHE(passthrough) → UPCOMP → DRIVE → ROOM
//==============================================================================

void VocalFlowAudioProcessor::processBlock(juce::AudioBuffer<float>& buffer,
                                            juce::MidiBuffer& midiMessages)
{
    juce::ScopedNoDenormals noDenormals;
    juce::ignoreUnused(midiMessages);

    // Clear any extra output channels that have no corresponding input
    for (int i = getTotalNumInputChannels(); i < getTotalNumOutputChannels(); ++i)
        buffer.clear(i, 0, buffer.getNumSamples());

    //==========================================================================
    // Read all 4 parameters — atomic loads (real-time safe)
    //==========================================================================
    const float smoothe = parameters.getRawParameterValue("SMOOTHE")->load();
    const float upcomp  = parameters.getRawParameterValue("UPCOMP")->load();
    const float drive   = parameters.getRawParameterValue("DRIVE")->load();
    const float room    = parameters.getRawParameterValue("ROOM")->load();

    juce::ignoreUnused(smoothe); // Phase 4.2 will use this

    const int numChannels = buffer.getNumChannels();
    const int numSamples  = buffer.getNumSamples();

    //==========================================================================
    // SMOOTHE block — passthrough (Phase 4.2: Smoothe filterbank implementation)
    //==========================================================================
    // Audio passes through unchanged in Phase 4.1.
    // Phase 4.2 will implement the dynamic resonance suppressor here.

    //==========================================================================
    // UPCOMP block — upward compressor (custom RMS envelope + gain computer)
    //==========================================================================
    if (upcomp > 0.0f)
    {
        // Derive internal parameters from macro knob
        const float threshold_dBFS = juce::jmap(upcomp, 0.0f, 1.0f, -6.0f, -30.0f);
        const float ratio          = 1.0f + upcomp * 1.5f;        // 1.0:1 to 2.5:1
        const float makeup_linear  = 1.0f + upcomp * 0.5f;        // subtle auto makeup

        for (int sample = 0; sample < numSamples; ++sample)
        {
            // --- Envelope follower: peak-hold with exponential release ---
            // Use the louder channel to drive the envelope (summed mono estimate)
            float inputLevel = 0.0f;
            for (int ch = 0; ch < numChannels; ++ch)
                inputLevel = std::max(inputLevel, std::abs(buffer.getReadPointer(ch)[sample]));

            // Exponential envelope: fast attack (catch peaks), slow release
            if (inputLevel > upcompEnvelope)
                upcompEnvelope = inputLevel + upcompAttackCoeff  * (upcompEnvelope - inputLevel);
            else
                upcompEnvelope = inputLevel + upcompReleaseCoeff * (upcompEnvelope - inputLevel);

            // --- Upward gain computer ---
            float gain_linear = 1.0f;

            // Only apply gain if envelope is above the noise floor (prevents noise floor uplift)
            if (upcompEnvelope > 1e-4f)
            {
                const float level_dBFS = 20.0f * std::log10(upcompEnvelope + 1e-9f);

                float gain_dB = 0.0f;
                if (level_dBFS < threshold_dBFS)
                {
                    // Below threshold: apply upward expansion gain
                    const float deficit = threshold_dBFS - level_dBFS;
                    gain_dB = deficit * (1.0f - 1.0f / ratio);
                }
                // Above threshold: no gain (pass-through)

                gain_linear = std::pow(10.0f, gain_dB / 20.0f) * makeup_linear;
            }

            // --- Smooth gain to prevent zipper noise (~5 ms smoothing) ---
            upcompGainSmooth = upcompGainSmooth * 0.99f + gain_linear * 0.01f;

            // --- Apply smoothed gain to all channels ---
            for (int ch = 0; ch < numChannels; ++ch)
                buffer.getWritePointer(ch)[sample] *= upcompGainSmooth;
        }
    }

    //==========================================================================
    // DRIVE block — piecewise gain (Zone 1: clean trim, Zone 2: soft saturation)
    // 10 ms parameter smoothing applied per-sample to eliminate zipper noise
    //==========================================================================
    for (int sample = 0; sample < numSamples; ++sample)
    {
        // Smooth the DRIVE parameter value
        driveSmoothValue = driveSmoothValue * driveSmoothing + drive * (1.0f - driveSmoothing);
        const float d = driveSmoothValue;

        float outputSample = 0.0f;

        for (int ch = 0; ch < numChannels; ++ch)
        {
            const float inputSample = buffer.getReadPointer(ch)[sample];
            float processed = 0.0f;

            if (d < 0.5f)
            {
                // Zone 1: clean gain trim — linear gain from 0.5 (-6 dB) to 1.0 (0 dB)
                const float gain = 0.5f + d * 1.0f; // 0.5 to 1.0
                processed = inputSample * gain;
            }
            else
            {
                // Zone 2: soft saturation with asymmetric tanh waveshaping
                // Even-order harmonics introduced via DC offset (0.03f) for warm character
                const float driveAmt   = (d - 0.5f) * 2.0f;            // 0.0 to 1.0
                const float satGain    = 1.0f + driveAmt * 1.5f;       // 1.0 to 2.5 pre-gain
                const float postGain   = 1.0f / std::tanh(satGain);    // level compensation

                // Asymmetric tanh: DC offset adds even-order harmonic content
                processed = (std::tanh(satGain * inputSample + 0.03f) - std::tanh(0.03f)) * postGain;
            }

            buffer.getWritePointer(ch)[sample] = processed;
            outputSample += processed;
        }

        juce::ignoreUnused(outputSample);
    }

    //==========================================================================
    // ROOM block — pre-delay + juce::dsp::Reverb + dry/wet mixer
    // DryWetMixer wraps the entire wet path (pre-delay + reverb)
    //==========================================================================
    if (room > 0.0f)
    {
        // Compute reverb parameters from macro
        juce::dsp::Reverb::Parameters reverbParams;
        reverbParams.roomSize   = 0.1f + room * 0.35f;  // 0.10 to 0.45
        reverbParams.damping    = 0.6f;                  // fixed — warmth tuned for vocals
        reverbParams.width      = 0.8f;                  // gentle stereo spread
        reverbParams.wetLevel   = 1.0f;                  // DryWetMixer handles blend
        reverbParams.dryLevel   = 0.0f;                  // DryWetMixer handles dry
        reverbParams.freezeMode = 0.0f;
        reverb.setParameters(reverbParams);

        // Compute pre-delay: ROOM maps 0–20 ms
        const int preDelaySamples = static_cast<int>(room * 20.0f / 1000.0f
                                                      * static_cast<float>(getSampleRate()));
        preDelay.setDelay(static_cast<float>(preDelaySamples));

        // Update DryWetMixer wet proportion and latency compensation
        const float wetProportion = room * 0.35f;         // 0.0 to 0.35
        dryWetMixer.setWetMixProportion(wetProportion);
        dryWetMixer.setWetLatency(static_cast<float>(preDelaySamples));

        juce::dsp::AudioBlock<float> block(buffer);

        // 1. Capture dry signal (with latency compensation for pre-delay)
        dryWetMixer.pushDrySamples(block);

        // 2. Push signal through pre-delay line
        for (int ch = 0; ch < numChannels; ++ch)
        {
            auto* channelData = buffer.getWritePointer(ch);
            for (int s = 0; s < numSamples; ++s)
            {
                preDelay.pushSample(ch, channelData[s]);
                channelData[s] = preDelay.popSample(ch);
            }
        }

        // 3. Process pre-delayed signal through reverb (Pattern #17)
        juce::dsp::ProcessContextReplacing<float> context(block);
        reverb.process(context);

        // 4. Mix dry and wet signals
        dryWetMixer.mixWetSamples(block);
    }
    // At ROOM=0.0: skip reverb entirely for CPU savings (dry signal passes through unchanged)
}

//==============================================================================
// Editor
//==============================================================================

juce::AudioProcessorEditor* VocalFlowAudioProcessor::createEditor()
{
    return new VocalFlowAudioProcessorEditor(*this);
}

//==============================================================================
// State Management (DAW preset save/load)
//==============================================================================

void VocalFlowAudioProcessor::getStateInformation(juce::MemoryBlock& destData)
{
    auto state = parameters.copyState();
    std::unique_ptr<juce::XmlElement> xml(state.createXml());
    copyXmlToBinary(*xml, destData);
}

void VocalFlowAudioProcessor::setStateInformation(const void* data, int sizeInBytes)
{
    std::unique_ptr<juce::XmlElement> xmlState(getXmlFromBinary(data, sizeInBytes));

    if (xmlState != nullptr && xmlState->hasTagName(parameters.state.getType()))
        parameters.replaceState(juce::ValueTree::fromXml(*xmlState));
}

//==============================================================================
// Factory Function
//==============================================================================

juce::AudioProcessor* JUCE_CALLTYPE createPluginFilter()
{
    return new VocalFlowAudioProcessor();
}
