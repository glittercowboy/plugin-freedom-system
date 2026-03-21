#pragma once
#include <juce_gui_extra/juce_gui_extra.h>
#include "PluginProcessor.h"

class FATAudioProcessorEditor : public juce::AudioProcessorEditor
{
public:
    FATAudioProcessorEditor(FATAudioProcessor&);
    ~FATAudioProcessorEditor() override;

    void paint(juce::Graphics&) override;
    void resized() override;

private:
    FATAudioProcessor& processorRef;

    // CRITICAL ORDER: relays first (destroyed last)
    //                 webView second (depends on relays via withOptionsFrom)
    //                 attachments last (destroyed first — stop using webView/relays)
    std::unique_ptr<juce::WebSliderRelay> attackRelay;
    std::unique_ptr<juce::WebSliderRelay> releaseRelay;
    std::unique_ptr<juce::WebSliderRelay> widthRelay;
    std::unique_ptr<juce::WebSliderRelay> distortionRelay;
    std::unique_ptr<juce::WebSliderRelay> subBoostRelay;

    std::unique_ptr<juce::WebBrowserComponent> webView;

    std::unique_ptr<juce::WebSliderParameterAttachment> attackAttachment;
    std::unique_ptr<juce::WebSliderParameterAttachment> releaseAttachment;
    std::unique_ptr<juce::WebSliderParameterAttachment> widthAttachment;
    std::unique_ptr<juce::WebSliderParameterAttachment> distortionAttachment;
    std::unique_ptr<juce::WebSliderParameterAttachment> subBoostAttachment;

    // File chooser for LOAD SAMPLE button
    std::unique_ptr<juce::FileChooser> fileChooser;

    std::optional<juce::WebBrowserComponent::Resource> getResource(const juce::String& url);

    JUCE_DECLARE_NON_COPYABLE_WITH_LEAK_DETECTOR(FATAudioProcessorEditor)
};
