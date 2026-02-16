#pragma once

#include <juce_gui_extra/juce_gui_extra.h>
#include "PluginProcessor.h"

//==============================================================================
// NineONineEditor
// Stage 3: Full WebView UI with all 70 parameter bindings
//
// CRITICAL MEMBER DECLARATION ORDER (Pattern #11)
// Members are destroyed in REVERSE order of declaration.
// Attachments must be destroyed BEFORE webView and relays.
//
// ORDER: sliderRelays -> webView -> sliderAttachments
//==============================================================================
class NineONineEditor : public juce::AudioProcessorEditor
{
public:
    explicit NineONineEditor(NineONineAudioProcessor&);
    ~NineONineEditor() override;

    void paint(juce::Graphics&) override {}
    void resized() override;

private:
    NineONineAudioProcessor& processorRef;

    // =========================================================================
    // 1. RELAYS FIRST — no dependencies (Pattern #11)
    // All 70 parameters use WebSliderRelay (works for float, int, and choice)
    // =========================================================================
    std::vector<std::unique_ptr<juce::WebSliderRelay>> sliderRelays;

    // =========================================================================
    // 2. WEBVIEW SECOND — depends on relays via withOptionsFrom() (Pattern #11)
    // =========================================================================
    std::unique_ptr<juce::WebBrowserComponent> webView;

    // =========================================================================
    // 3. ATTACHMENTS LAST — depend on both relays and webView (Pattern #11)
    // =========================================================================
    std::vector<std::unique_ptr<juce::WebSliderParameterAttachment>> sliderAttachments;

    // Resource provider for WebView (Pattern #8 - explicit URL mapping)
    std::optional<juce::WebBrowserComponent::Resource> getResource(const juce::String& url);

    JUCE_DECLARE_NON_COPYABLE_WITH_LEAK_DETECTOR(NineONineEditor)
};
