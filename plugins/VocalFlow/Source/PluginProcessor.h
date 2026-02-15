#pragma once

#include <juce_audio_processors/juce_audio_processors.h>
#include <juce_dsp/juce_dsp.h>

class VocalFlowAudioProcessor : public juce::AudioProcessor
{
public:
    VocalFlowAudioProcessor();
    ~VocalFlowAudioProcessor() override;

    void prepareToPlay(double sampleRate, int samplesPerBlock) override;
    void releaseResources() override;
    void processBlock(juce::AudioBuffer<float>&, juce::MidiBuffer&) override;

    juce::AudioProcessorEditor* createEditor() override;
    bool hasEditor() const override { return true; }

    const juce::String getName() const override { return "VocalFlow"; }

    // VocalFlow is an audio effect — no MIDI
    bool acceptsMidi() const override { return false; }
    bool producesMidi() const override { return false; }
    bool isMidiEffect() const override { return false; }

    double getTailLengthSeconds() const override { return 2.0; }

    int getNumPrograms() override { return 1; }
    int getCurrentProgram() override { return 0; }
    void setCurrentProgram(int) override {}
    const juce::String getProgramName(int) override { return {}; }
    void changeProgramName(int, const juce::String&) override {}

    void getStateInformation(juce::MemoryBlock& destData) override;
    void setStateInformation(const void* data, int sizeInBytes) override;

    // APVTS — accessible by PluginEditor for parameter attachments
    juce::AudioProcessorValueTreeState parameters;

private:
    // Parameter layout creation — called once during construction
    static juce::AudioProcessorValueTreeState::ParameterLayout createParameterLayout();

    //==============================================================================
    // DSP Components — declared BEFORE APVTS to ensure correct construction order
    //==============================================================================

    // DSP spec (set once in prepareToPlay, used by all components)
    juce::dsp::ProcessSpec spec;

    //==============================================================================
    // Smoothe Module — 12-band dynamic notch filterbank
    //==============================================================================

    static constexpr int NUM_SMOOTHE_BANDS = 12;

    // Fixed vocal problem frequencies for the filterbank (Hz)
    static constexpr float SMOOTHE_FREQS[NUM_SMOOTHE_BANDS] = {
        250.f, 315.f, 400.f, 800.f, 1000.f, 1600.f,
        2500.f, 3150.f, 4000.f, 5000.f, 6300.f, 8000.f
    };

    // ProcessorDuplicator wraps a mono IIR filter for stereo operation
    using FilterType = juce::dsp::IIR::Filter<float>;
    using FilterCoeffs = juce::dsp::IIR::Coefficients<float>;
    using FilterDup = juce::dsp::ProcessorDuplicator<FilterType, FilterCoeffs>;

    // Per-band bandpass filters (for detecting signal energy at each frequency)
    std::array<FilterDup, NUM_SMOOTHE_BANDS> smootheDetectionFilters;

    // Per-band notch filters applied to the main signal when resonance detected
    std::array<FilterDup, NUM_SMOOTHE_BANDS> smootheNotchFilters;

    // Per-band, per-channel RMS envelope state — [band][channel]
    float smootheEnvelopes[NUM_SMOOTHE_BANDS][2] = {};

    // Exponential release coefficient for envelope follower (~50ms release)
    float smootheEnvCoeff = 0.999f;

    // Pre-allocated scratch buffer for detection (bandpass copies) — no alloc in processBlock
    juce::AudioBuffer<float> smootheDetectionBuf;

    // Room Module: juce::dsp::Reverb + pre-delay line + dry/wet mixer
    juce::dsp::Reverb reverb;
    juce::dsp::DelayLine<float, juce::dsp::DelayLineInterpolationTypes::Linear> preDelay { 48000 }; // 48k max headroom (resized in prepareToPlay)
    juce::dsp::DryWetMixer<float> dryWetMixer;

    //==============================================================================
    // UpComp Module — custom RMS envelope follower + upward gain computer
    //==============================================================================

    float upcompEnvelope    = 0.0f;  // Running RMS envelope value
    float upcompGainSmooth  = 1.0f;  // Smoothed gain (to avoid zipper noise)

    // Exponential smoothing coefficients — computed in prepareToPlay
    float upcompAttackCoeff  = 0.0f; // exp(-1 / (10ms * sampleRate))
    float upcompReleaseCoeff = 0.0f; // exp(-1 / (100ms * sampleRate))

    //==============================================================================
    // Drive Module — parameter smoothing to prevent zipper noise
    //==============================================================================

    float driveSmoothValue = 0.5f;  // Smoothed DRIVE parameter (10ms smoothing)
    float driveSmoothing   = 0.0f;  // Per-sample smoothing coefficient — set in prepareToPlay

    JUCE_DECLARE_NON_COPYABLE_WITH_LEAK_DETECTOR(VocalFlowAudioProcessor)
};
