#include "PluginEditor.h"
#include "BinaryData.h"

CUTAudioProcessorEditor::CUTAudioProcessorEditor(CUTAudioProcessor& p)
    : AudioProcessorEditor(&p), processorRef(p)
{
    // Step 1: Create relay FIRST (no dependencies)
    cutRelay = std::make_unique<juce::WebSliderRelay>("CUT");

    // Step 2: Create WebView SECOND (registers relay via withOptionsFrom)
    webView = std::make_unique<juce::WebBrowserComponent>(
        juce::WebBrowserComponent::Options{}
            .withNativeIntegrationEnabled()
            .withResourceProvider([this](const auto& url) { return getResource(url); })
            .withKeepPageLoadedWhenBrowserIsHidden()
            .withOptionsFrom(*cutRelay)
    );

    // Step 3: Create attachment LAST (depends on both relay and webView)
    // Pattern 12: JUCE 8 requires three parameters (nullptr = no undo manager)
    cutAttachment = std::make_unique<juce::WebSliderParameterAttachment>(
        *processorRef.parameters.getParameter("CUT"),
        *cutRelay,
        nullptr
    );

    addAndMakeVisible(*webView);
    webView->goToURL(juce::WebBrowserComponent::getResourceProviderRoot());

    setSize(400, 400);
    setResizable(false, false);
}

CUTAudioProcessorEditor::~CUTAudioProcessorEditor()
{
    // Destruction order is automatic (reverse of declaration):
    // cutAttachment destroyed first, then webView, then cutRelay
}

void CUTAudioProcessorEditor::paint(juce::Graphics& g)
{
    // WebView handles all painting
    juce::ignoreUnused(g);
}

void CUTAudioProcessorEditor::resized()
{
    if (webView != nullptr)
        webView->setBounds(getLocalBounds());
}

std::optional<juce::WebBrowserComponent::Resource>
CUTAudioProcessorEditor::getResource(const juce::String& url)
{
    // Pattern 8: Explicit URL mapping (BinaryData flattens paths, generic loops break)
    auto makeResource = [](const char* data, int size, const char* mimeType)
        -> juce::WebBrowserComponent::Resource
    {
        return {
            std::vector<std::byte>(
                reinterpret_cast<const std::byte*>(data),
                reinterpret_cast<const std::byte*>(data) + size
            ),
            juce::String(mimeType)
        };
    };

    if (url == "/" || url == "/index.html")
        return makeResource(BinaryData::index_html,
                            BinaryData::index_htmlSize,
                            "text/html");

    if (url == "/js/juce/index.js")
        return makeResource(BinaryData::index_js,
                            BinaryData::index_jsSize,
                            "text/javascript");

    // Pattern 13: check_native_interop.js REQUIRED — missing causes silent bridge failure
    if (url == "/js/juce/check_native_interop.js")
        return makeResource(BinaryData::check_native_interop_js,
                            BinaryData::check_native_interop_jsSize,
                            "text/javascript");

    return std::nullopt;
}
