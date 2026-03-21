#pragma once

#include <juce_audio_processors/juce_audio_processors.h>
#include <juce_audio_formats/juce_audio_formats.h>
#include <juce_dsp/juce_dsp.h>

class FATAudioProcessor : public juce::AudioProcessor
{
public:
    FATAudioProcessor();
    ~FATAudioProcessor() override;

    void prepareToPlay(double sampleRate, int samplesPerBlock) override;
    void releaseResources() override;
    bool isBusesLayoutSupported(const BusesLayout& layouts) const override;
    void processBlock(juce::AudioBuffer<float>&, juce::MidiBuffer&) override;

    juce::AudioProcessorEditor* createEditor() override;
    bool hasEditor() const override { return true; }

    const juce::String getName() const override { return JucePlugin_Name; }
    bool acceptsMidi() const override { return true; }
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

    // Public method for WAV loading (called from PluginEditor)
    void loadSample(const juce::File& file);

    // Callback: fired (on message thread) when voice activates (true) or goes silent (false)
    std::function<void(bool)> onActiveStateChanged;

    juce::AudioProcessorValueTreeState parameters;

    // Non-APVTS state
    juce::String wavPath;

private:
    static juce::AudioProcessorValueTreeState::ParameterLayout createParameterLayout();

    // WAV loading
    juce::AudioFormatManager formatManager;
    std::unique_ptr<juce::AudioBuffer<float>> sampleBuffer;
    std::atomic<bool> sampleLoaded { false };

    // Voice phase state machine
    enum class VoicePhase { IDLE, ATTACK, SUSTAIN, RELEASE };
    VoicePhase voicePhase { VoicePhase::IDLE };

    // Playback state — double for fractional interpolation
    double playbackPosition { 0.0 };
    double playbackRate { 1.0 };   // pow(2, (midiNote - 60) / 12.0)
    float velocity { 1.0f };

    // Envelope state
    double currentSampleRate { 44100.0 };
    int attackSamplesElapsed { 0 };
    int releaseSamplesElapsed { 0 };
    float releaseStartAmp { 0.0f };
    float currentAmp { 0.0f };

    // Sub boost IIR filter (stereo via ProcessorDuplicator)
    using IIRFilter = juce::dsp::IIR::Filter<float>;
    using StereoIIR = juce::dsp::ProcessorDuplicator<IIRFilter, juce::dsp::IIR::Coefficients<float>>;
    StereoIIR subBoostFilter;
    float lastSubBoostDb { -1.0f }; // Track last value to detect changes

    JUCE_DECLARE_NON_COPYABLE_WITH_LEAK_DETECTOR(FATAudioProcessor)
};
