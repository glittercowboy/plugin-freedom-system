#pragma once

#include <JuceHeader.h>

#include "YinPitchDetector.h"
#include "ScaleIntervalEngine.h"
#include "PhaseVocoder.h"

class HarmIntAudioProcessor final : public juce::AudioProcessor
{
public:
    HarmIntAudioProcessor();
    ~HarmIntAudioProcessor() override = default;

    void prepareToPlay (double sampleRate, int samplesPerBlock) override;
    void releaseResources() override;

#if !JucePlugin_IsMidiEffect
    bool isBusesLayoutSupported (const BusesLayout& layouts) const override;
#endif

    void processBlock (juce::AudioBuffer<float>&, juce::MidiBuffer&) override;

    juce::AudioProcessorEditor* createEditor() override;
    bool hasEditor() const override;

    const juce::String getName() const override;

    bool acceptsMidi() const override;
    bool producesMidi() const override;
    bool isMidiEffect() const override;
    double getTailLengthSeconds() const override;

    int getNumPrograms() override;
    int getCurrentProgram() override;
    void setCurrentProgram (int index) override;
    const juce::String getProgramName (int index) override;
    void changeProgramName (int index, const juce::String& newName) override;

    void getStateInformation (juce::MemoryBlock& destData) override;
    void setStateInformation (const void* data, int sizeInBytes) override;

    // APVTS — public so PluginEditor can attach listeners / relays in Stage 3
    juce::AudioProcessorValueTreeState apvts;

private:
    // -----------------------------------------------------------------------
    // Parameter layout (called once during construction)
    // -----------------------------------------------------------------------
    static juce::AudioProcessorValueTreeState::ParameterLayout createParameterLayout();

    // -----------------------------------------------------------------------
    // Cached parameter pointers — set in constructor, read on audio thread
    // AudioParameterChoice / Float / Bool are safe to read from the audio
    // thread using their typed accessors (->get(), ->getIndex(), etc.)
    // -----------------------------------------------------------------------
    juce::AudioParameterChoice* rootNoteParam    { nullptr };
    juce::AudioParameterChoice* scaleTypeParam   { nullptr };
    juce::AudioParameterChoice* intervalParam    { nullptr };
    juce::AudioParameterFloat*  mixParam         { nullptr };
    juce::AudioParameterFloat*  harmonyLevelParam{ nullptr };
    juce::AudioParameterBool*   midiLearnParam   { nullptr };

    // -----------------------------------------------------------------------
    // DSP members — prepared in prepareToPlay(), used in processBlock()
    // Stage 1: passthrough with DryWetMixer + Gain scaffolding
    // Stage 2 (Phase 3.2): YIN pitch detector + scale/interval engine
    // Stage 2 (Phase 3.3): Phase Vocoder pitch shifter (todo)
    // -----------------------------------------------------------------------
    juce::dsp::DryWetMixer<float> dryWetMixer;
    juce::dsp::Gain<float>        harmonyGain;

    // Phase 3.2 — pitch detection and scale/interval math
    YinPitchDetector    yinDetector;
    ScaleIntervalEngine scaleEngine;

    // Pre-allocated harmony buffer: Phase 3.3 (Phase Vocoder) writes into this.
    // Declared now so processBlock and the header don't need changes in 3.3.
    juce::AudioBuffer<float> harmonyBuffer;

    // Most-recent pitch-shift ratio from scale engine (updated every YIN hop).
    // Phase 3.3 reads this to drive the Phase Vocoder.
    // When YIN is unvoiced the last valid ratio is held (avoids transient gaps).
    float currentPitchRatio { 1.0f };

    // Stage 2 (Phase 3.3): Phase Vocoder pitch shifter
    PhaseVocoder pitchVocoder;

    JUCE_DECLARE_NON_COPYABLE_WITH_LEAK_DETECTOR (HarmIntAudioProcessor)
};
