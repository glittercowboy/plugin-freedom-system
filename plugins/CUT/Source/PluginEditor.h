#pragma once
#include <juce_gui_extra/juce_gui_extra.h>
#include "PluginProcessor.h"

class CUTAudioProcessorEditor : public juce::AudioProcessorEditor
{
public:
    explicit CUTAudioProcessorEditor(CUTAudioProcessor& p);
    ~CUTAudioProcessorEditor() override;

    void paint(juce::Graphics&) override;
    void resized() override;

private:
    std::optional<juce::WebBrowserComponent::Resource> getResource(const juce::String& url);

    CUTAudioProcessor& processorRef;

    // CRITICAL ORDER: Relays first (destroyed last)
    //                 WebView second (depends on relays via withOptionsFrom)
    //                 Attachments last (destroyed first — stop using webView/relays)
    std::unique_ptr<juce::WebSliderRelay> cutRelay;
    std::unique_ptr<juce::WebBrowserComponent> webView;
    std::unique_ptr<juce::WebSliderParameterAttachment> cutAttachment;

    JUCE_DECLARE_NON_COPYABLE_WITH_LEAK_DETECTOR(CUTAudioProcessorEditor)
};
