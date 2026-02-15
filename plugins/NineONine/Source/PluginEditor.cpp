#include "PluginEditor.h"
#include <BinaryData.h>

//==============================================================================
// Constructor
//==============================================================================
NineONineAudioProcessorEditor::NineONineAudioProcessorEditor(NineONineAudioProcessor& p)
    : AudioProcessorEditor(&p), processorRef(p)
{
    // Stage 1: Create WebView with resource provider
    // Pattern 11: Relays -> WebView -> Attachments (no relays in Stage 1)
    webView = std::make_unique<juce::WebBrowserComponent>(
        juce::WebBrowserComponent::Options{}
            .withNativeIntegrationEnabled()
            .withResourceProvider([this](const juce::String& url) { return getResource(url); })
    );

    addAndMakeVisible(*webView);
    webView->goToURL(juce::WebBrowserComponent::getResourceProviderRoot());

    // 900x600 - wide layout for 11 drum voices
    setSize(900, 600);
}

NineONineAudioProcessorEditor::~NineONineAudioProcessorEditor()
{
}

//==============================================================================
// Paint - fallback if WebView does not load
//==============================================================================
void NineONineAudioProcessorEditor::paint(juce::Graphics& g)
{
    g.fillAll(juce::Colour(0xff1a1a1a));

    g.setColour(juce::Colours::white);
    g.setFont(28.0f);
    g.drawFittedText("NineONine", getLocalBounds().removeFromTop(80), juce::Justification::centred, 1);

    g.setFont(14.0f);
    g.setColour(juce::Colour(0xff888888));
    g.drawFittedText("Stage 1 - Foundation Shell",
                     getLocalBounds().removeFromBottom(40),
                     juce::Justification::centred, 1);

    g.drawFittedText("70 parameters implemented | 11 voices | MIDI routing ready",
                     getLocalBounds().reduced(20).removeFromBottom(60),
                     juce::Justification::centred, 1);
}

//==============================================================================
// Resized
//==============================================================================
void NineONineAudioProcessorEditor::resized()
{
    webView->setBounds(getLocalBounds());
}

//==============================================================================
// WebView Resource Provider - Pattern 8: Explicit URL mapping (REQUIRED)
// BinaryData flattens paths: js/juce/index.js -> index_js
// Explicit mapping bridges this gap reliably.
//==============================================================================
std::optional<juce::WebBrowserComponent::Resource>
NineONineAudioProcessorEditor::getResource(const juce::String& url)
{
    auto makeVector = [](const char* data, int size)
    {
        return std::vector<std::byte>(
            reinterpret_cast<const std::byte*>(data),
            reinterpret_cast<const std::byte*>(data) + size
        );
    };

    // Serve index.html for root or explicit path
    if (url == "/" || url == "/index.html")
    {
        return juce::WebBrowserComponent::Resource {
            makeVector(BinaryData::index_html, BinaryData::index_htmlSize),
            juce::String("text/html")
        };
    }

    // JUCE WebView bridge - required for parameter bindings (Stage 3)
    if (url == "/js/juce/index.js")
    {
        return juce::WebBrowserComponent::Resource {
            makeVector(BinaryData::index_js, BinaryData::index_jsSize),
            juce::String("text/javascript")
        };
    }

    // Pattern 13: check_native_interop.js REQUIRED for WebView initialization
    if (url == "/js/juce/check_native_interop.js")
    {
        return juce::WebBrowserComponent::Resource {
            makeVector(BinaryData::check_native_interop_js,
                       BinaryData::check_native_interop_jsSize),
            juce::String("text/javascript")
        };
    }

    // 404 - resource not found
    return std::nullopt;
}
