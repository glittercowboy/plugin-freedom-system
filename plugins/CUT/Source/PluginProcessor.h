#pragma once
#include <juce_audio_processors/juce_audio_processors.h>
#include <juce_dsp/juce_dsp.h>

class CUTAudioProcessor : public juce::AudioProcessor
{
public:
    CUTAudioProcessor();
    ~CUTAudioProcessor() override;

    void prepareToPlay(double sampleRate, int samplesPerBlock) override;
    void releaseResources() override;
    void processBlock(juce::AudioBuffer<float>&, juce::MidiBuffer&) override;

    juce::AudioProcessorEditor* createEditor() override;
    bool hasEditor() const override { return true; }

    const juce::String getName() const override { return "CUT"; }
    bool acceptsMidi() const override { return false; }
    bool producesMidi() const override { return false; }
    bool isMidiEffect() const override { return false; }
    double getTailLengthSeconds() const override { return 0.0; }

    int getNumPrograms() override { return 1; }
    int getCurrentProgram() override { return 0; }
    void setCurrentProgram(int) override {}
    const juce::String getProgramName(int) override { return {}; }
    void changeProgramName(int, const juce::String&) override {}

    void getStateInformation(juce::MemoryBlock& destData) override;
    void setStateInformation(const void* data, int sizeInBytes) override;

    // Public access to parameters for editor (WebView attachment)
    juce::AudioProcessorValueTreeState parameters;

private:
    static juce::AudioProcessorValueTreeState::ParameterLayout createParameterLayout();

    // -------------------------------------------------------------------------
    // Phase 4.1: Core DSP Components
    // (declared BEFORE APVTS to ensure correct construction order)
    // -------------------------------------------------------------------------

    // Dry/wet blending — captures dry before processing, mixes after
    juce::dsp::DryWetMixer<float> dryWetMixer;

    // Soft clipper (tanh waveshaper — emulates Logic Overdrive at 0 dB drive)
    juce::dsp::WaveShaper<float, std::function<float(float)>> waveShaper;

    // Post-waveshaper output attenuation: -1.0 dB (fixed constant)
    juce::dsp::Gain<float> postGain;

    // Tone filter: high-shelf at 20kHz (stereo via ProcessorDuplicator)
    using IIRFilter = juce::dsp::IIR::Filter<float>;
    using IIRCoefficients = juce::dsp::IIR::Coefficients<float>;
    juce::dsp::ProcessorDuplicator<IIRFilter, IIRCoefficients> toneFilter;

    // Parameter smoothing: prevents clicking when CUT is swept rapidly
    juce::SmoothedValue<float> smoothedCut;

    // -------------------------------------------------------------------------
    // Phase 4.2: Expander state (declared now, used in Phase 4.2)
    // -------------------------------------------------------------------------
    float releaseCoeff = 0.0f;  // Calculated in prepareToPlay: exp(-1/(sr * 0.098))
    float envelope = 0.0f;      // Expander envelope follower state (stereo-linked)

    JUCE_DECLARE_NON_COPYABLE_WITH_LEAK_DETECTOR(CUTAudioProcessor)
};
