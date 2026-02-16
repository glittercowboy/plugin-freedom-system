#pragma once
#include "PluginProcessor.h"

class CUTAudioProcessorEditor : public juce::AudioProcessorEditor
{
public:
    explicit CUTAudioProcessorEditor(CUTAudioProcessor&);
    ~CUTAudioProcessorEditor() override;

    void paint(juce::Graphics&) override;
    void resized() override;

private:
    CUTAudioProcessor& processorRef;

    JUCE_DECLARE_NON_COPYABLE_WITH_LEAK_DETECTOR(CUTAudioProcessorEditor)
};
