#include "PluginEditor.h"
#include "BinaryData.h"
#include <vector>

FATAudioProcessorEditor::FATAudioProcessorEditor(FATAudioProcessor& p)
    : AudioProcessorEditor(&p), processorRef(p)
{
    // Step 1: Create relays FIRST (no dependencies)
    attackRelay     = std::make_unique<juce::WebSliderRelay>("attack");
    releaseRelay    = std::make_unique<juce::WebSliderRelay>("release");
    widthRelay      = std::make_unique<juce::WebSliderRelay>("width");
    distortionRelay = std::make_unique<juce::WebSliderRelay>("distortion");
    subBoostRelay   = std::make_unique<juce::WebSliderRelay>("sub_boost");

    // Step 2: Create WebView SECOND (registers all relays via withOptionsFrom)
    webView = std::make_unique<juce::WebBrowserComponent>(
        juce::WebBrowserComponent::Options{}
            .withNativeIntegrationEnabled()
            .withResourceProvider([this](const auto& url) { return getResource(url); })
            .withKeepPageLoadedWhenBrowserIsHidden()
            .withOptionsFrom(*attackRelay)
            .withOptionsFrom(*releaseRelay)
            .withOptionsFrom(*widthRelay)
            .withOptionsFrom(*distortionRelay)
            .withOptionsFrom(*subBoostRelay)
            .withNativeFunction("getDarkMode", [this](auto& /*args*/, auto complete)
            {
                complete(juce::var(processorRef.darkMode));
            })
            .withNativeFunction("setDarkMode", [this](auto& args, auto complete)
            {
                if (args.size() > 0 && args[0].isObject())
                {
                    if (auto* obj = args[0].getDynamicObject())
                    {
                        processorRef.darkMode = (bool) obj->getProperty("dark");
                        processorRef.saveGlobalPrefs();
                    }
                }
                complete(juce::var(true));
            })
            .withNativeFunction("loadSample", [this](auto& /*args*/, auto complete)
            {
                // FileChooser must run on the message (UI) thread — Pattern 5
                fileChooser = std::make_unique<juce::FileChooser>(
                    "Load WAV Sample",
                    juce::File{},
                    "*.wav"
                );

                fileChooser->launchAsync(
                    juce::FileBrowserComponent::openMode |
                    juce::FileBrowserComponent::canSelectFiles,
                    [this, complete](const juce::FileChooser& fc)
                    {
                        auto results = fc.getResults();
                        if (results.isEmpty())
                        {
                            complete(juce::var(false));
                            return;
                        }

                        auto file = results[0];
                        processorRef.loadSample(file);

                        // Notify the WebView to update the filename display
                        auto filename = file.getFileName();
                        if (webView != nullptr)
                        {
                            auto js = juce::String("if(window.onSampleLoaded) window.onSampleLoaded(")
                                      + juce::JSON::toString(filename) + ");";
                            webView->evaluateJavascript(js, [](juce::WebBrowserComponent::EvaluationResult) {});
                        }

                        complete(juce::var(filename));
                    }
                );
            })
    );

    // Step 3: Create attachments LAST (Pattern 12: 3 args — JUCE 8 required)
    attackAttachment = std::make_unique<juce::WebSliderParameterAttachment>(
        *processorRef.parameters.getParameter("attack"),     *attackRelay,     nullptr);
    releaseAttachment = std::make_unique<juce::WebSliderParameterAttachment>(
        *processorRef.parameters.getParameter("release"),    *releaseRelay,    nullptr);
    widthAttachment = std::make_unique<juce::WebSliderParameterAttachment>(
        *processorRef.parameters.getParameter("width"),      *widthRelay,      nullptr);
    distortionAttachment = std::make_unique<juce::WebSliderParameterAttachment>(
        *processorRef.parameters.getParameter("distortion"), *distortionRelay, nullptr);
    subBoostAttachment = std::make_unique<juce::WebSliderParameterAttachment>(
        *processorRef.parameters.getParameter("sub_boost"),  *subBoostRelay,   nullptr);

    // Wire waveform peaks callback: processor sends peak data after loading a sample
    processorRef.onSamplePeaksReady = [this](const std::vector<float>& peaks)
    {
        if (webView == nullptr) return;

        // Build JSON array of peaks for drawWaveform()
        juce::String json = "[";
        for (size_t i = 0; i < peaks.size(); ++i)
        {
            json += juce::String(peaks[i], 4);
            if (i + 1 < peaks.size()) json += ",";
        }
        json += "]";

        auto js = "if(window.drawWaveform) window.drawWaveform(" + json + ");";
        webView->evaluateJavascript(js, [](juce::WebBrowserComponent::EvaluationResult) {});
    };

    // Wire active-state callback: processor notifies editor when voice activates/deactivates
    processorRef.onActiveStateChanged = [this](bool active)
    {
        if (webView != nullptr)
        {
            auto js = juce::String("if(window.onActiveStateChanged) window.onActiveStateChanged(")
                      + (active ? "true" : "false") + ");";
            webView->evaluateJavascript(js, [](juce::WebBrowserComponent::EvaluationResult) {});
        }
    };

    // Wire dark mode restore callback: called after setStateInformation restores project state
    processorRef.onDarkModeRestored = [this](bool isDark)
    {
        if (webView != nullptr)
        {
            auto js = juce::String("if(window.applyDarkMode) window.applyDarkMode(")
                      + (isDark ? "true" : "false") + ");";
            webView->evaluateJavascript(js, [](juce::WebBrowserComponent::EvaluationResult) {});
        }
    };

    addAndMakeVisible(*webView);
    webView->goToURL(juce::WebBrowserComponent::getResourceProviderRoot());

    setSize(700, 530);
    setResizable(false, false);
}

FATAudioProcessorEditor::~FATAudioProcessorEditor()
{
    // Clear callbacks before editor is destroyed — prevents dangling captures
    processorRef.onActiveStateChanged = nullptr;
    processorRef.onSamplePeaksReady = nullptr;
    processorRef.onDarkModeRestored = nullptr;

    // Destruction order is automatic (reverse of declaration):
    // attachments destroyed first, then webView, then relays
}

void FATAudioProcessorEditor::paint(juce::Graphics& g)
{
    // WebView handles all painting
    juce::ignoreUnused(g);
}

void FATAudioProcessorEditor::resized()
{
    if (webView != nullptr)
        webView->setBounds(getLocalBounds());
}

std::optional<juce::WebBrowserComponent::Resource>
FATAudioProcessorEditor::getResource(const juce::String& url)
{
    // Pattern 8: Explicit URL mapping (BinaryData flattens paths)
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

    // Pattern 13: check_native_interop.js REQUIRED — missing = frozen UI
    if (url == "/js/juce/check_native_interop.js")
        return makeResource(BinaryData::check_native_interop_js,
                            BinaryData::check_native_interop_jsSize,
                            "text/javascript");

    return std::nullopt;
}
