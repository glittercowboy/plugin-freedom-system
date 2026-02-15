#pragma once

#include <juce_gui_extra/juce_gui_extra.h>
#include "PluginProcessor.h"

class VocalFlowAudioProcessorEditor : public juce::AudioProcessorEditor
{
public:
    explicit VocalFlowAudioProcessorEditor(VocalFlowAudioProcessor& p);
    ~VocalFlowAudioProcessorEditor() override;

    void paint(juce::Graphics&) override;
    void resized() override;

private:
    std::optional<juce::WebBrowserComponent::Resource> getResource(const juce::String& url);

    VocalFlowAudioProcessor& processorRef;

    // =========================================================================
    // CRITICAL MEMBER DECLARATION ORDER (Pattern #11)
    // Members are destroyed in REVERSE order of declaration.
    // Attachments must be destroyed BEFORE webView and relays.
    // =========================================================================

    // 1. RELAYS FIRST — no dependencies
    std::unique_ptr<juce::WebSliderRelay> smootheRelay;
    std::unique_ptr<juce::WebSliderRelay> upcompRelay;
    std::unique_ptr<juce::WebSliderRelay> driveRelay;
    std::unique_ptr<juce::WebSliderRelay> roomRelay;

    // 2. WEBVIEW SECOND — depends on relays via withOptionsFrom()
    std::unique_ptr<juce::WebBrowserComponent> webView;

    // 3. ATTACHMENTS LAST — depend on both relays and webView
    std::unique_ptr<juce::WebSliderParameterAttachment> smootheAttachment;
    std::unique_ptr<juce::WebSliderParameterAttachment> upcompAttachment;
    std::unique_ptr<juce::WebSliderParameterAttachment> driveAttachment;
    std::unique_ptr<juce::WebSliderParameterAttachment> roomAttachment;

    JUCE_DECLARE_NON_COPYABLE_WITH_LEAK_DETECTOR(VocalFlowAudioProcessorEditor)
};
