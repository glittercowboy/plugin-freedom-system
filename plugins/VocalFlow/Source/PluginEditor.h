#pragma once

#include "PluginProcessor.h"

class VocalFlowAudioProcessorEditor : public juce::AudioProcessorEditor
{
public:
    explicit VocalFlowAudioProcessorEditor(VocalFlowAudioProcessor&);
    ~VocalFlowAudioProcessorEditor() override;

    void paint(juce::Graphics&) override;
    void resized() override;

private:
    VocalFlowAudioProcessor& processorRef;

    JUCE_DECLARE_NON_COPYABLE_WITH_LEAK_DETECTOR(VocalFlowAudioProcessorEditor)
};
