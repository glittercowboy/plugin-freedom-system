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
