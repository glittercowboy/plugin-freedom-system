#pragma once

#include <juce_gui_extra/juce_gui_extra.h>
#include "PluginProcessor.h"

//==============================================================================
// NineONineAudioProcessorEditor
// Stage 1: WebView shell with placeholder UI
// Stage 3 will add: full 909 UI with all 70 parameter bindings
//==============================================================================
class NineONineAudioProcessorEditor : public juce::AudioProcessorEditor
{
public:
    explicit NineONineAudioProcessorEditor(NineONineAudioProcessor&);
    ~NineONineAudioProcessorEditor() override;

    void paint(juce::Graphics&) override;
    void resized() override;

private:
    NineONineAudioProcessor& processorRef;

    // Resource provider for WebView (Pattern 8 - explicit URL mapping)
    std::optional<juce::WebBrowserComponent::Resource> getResource(const juce::String& url);

    // WebView members - order: Relays -> WebView -> Attachments (Pattern 11)
    // Stage 1: No relays or attachments yet - added in Stage 3 (GUI)
    std::unique_ptr<juce::WebBrowserComponent> webView;

    JUCE_DECLARE_NON_COPYABLE_WITH_LEAK_DETECTOR(NineONineAudioProcessorEditor)
};
