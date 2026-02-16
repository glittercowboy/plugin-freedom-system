#include "PluginEditor.h"
#include "BinaryData.h"

//==============================================================================
// NineONineEditor Constructor
//
// Pattern #11: Relays -> WebView -> Attachments (strict order)
// Pattern #12: WebSliderParameterAttachment requires 3 params (param, relay, nullptr)
//==============================================================================
NineONineEditor::NineONineEditor(NineONineAudioProcessor& p)
    : AudioProcessorEditor(&p), processorRef(p)
{
    // =========================================================================
    // All 70 parameter IDs in exact order matching APVTS registration
    // =========================================================================
    static const std::vector<juce::String> ALL_PARAM_IDS = {
        // Global (3)
        "MasterLevel", "FXMode", "FXMix",
        // FX params (12)
        "FX8_BitDepth", "FX8_SRReduce", "FX8_Drive",
        "FXTube_Drive", "FXTube_Tone", "FXTube_Bias",
        "FXChorus_Rate", "FXChorus_Depth", "FXChorus_Mode",
        "FXSlap_Time", "FXSlap_Feedback", "FXSlap_Tone",
        // Voice params — V0 Kick (5)
        "V0_Level", "V0_Pan", "V0_Tune", "V0_Attack", "V0_Decay",
        // V1 Snare (5)
        "V1_Level", "V1_Pan", "V1_Tune", "V1_Attack", "V1_Decay",
        // V2 RimShot (5)
        "V2_Level", "V2_Pan", "V2_Tune", "V2_Attack", "V2_Decay",
        // V3 Clap (5)
        "V3_Level", "V3_Pan", "V3_Tune", "V3_Attack", "V3_Decay",
        // V4 LowTom (5)
        "V4_Level", "V4_Pan", "V4_Tune", "V4_Attack", "V4_Decay",
        // V5 MidTom (5)
        "V5_Level", "V5_Pan", "V5_Tune", "V5_Attack", "V5_Decay",
        // V6 HiTom (5)
        "V6_Level", "V6_Pan", "V6_Tune", "V6_Attack", "V6_Decay",
        // V7 ClosedHat (5)
        "V7_Level", "V7_Pan", "V7_Tune", "V7_Attack", "V7_Decay",
        // V8 OpenHat (5)
        "V8_Level", "V8_Pan", "V8_Tune", "V8_Attack", "V8_Decay",
        // V9 Ride (5)
        "V9_Level", "V9_Pan", "V9_Tune", "V9_Attack", "V9_Decay",
        // V10 Crash (5)
        "V10_Level", "V10_Pan", "V10_Tune", "V10_Attack", "V10_Decay"
    };

    // =========================================================================
    // STEP 1: Create all relays FIRST (Pattern #11)
    // Must exist before WebView is constructed.
    // =========================================================================
    for (const auto& paramId : ALL_PARAM_IDS)
    {
        sliderRelays.push_back(std::make_unique<juce::WebSliderRelay>(paramId));
    }

    // =========================================================================
    // STEP 2: Build WebView Options with all relays registered (Pattern #11)
    // withNativeIntegrationEnabled() is REQUIRED for JUCE JS library to work.
    // withOptionsFrom() registers each relay so JS getSliderState() can find it.
    // =========================================================================
    juce::WebBrowserComponent::Options opts;
    opts = opts
        .withNativeIntegrationEnabled()
        .withResourceProvider([this](const auto& url) { return getResource(url); })
        .withKeepPageLoadedWhenBrowserIsHidden();

    for (const auto& relay : sliderRelays)
    {
        opts = opts.withOptionsFrom(*relay);
    }

    // =========================================================================
    // STEP 3: Construct WebView with fully configured Options
    // =========================================================================
    webView = std::make_unique<juce::WebBrowserComponent>(opts);

    // =========================================================================
    // STEP 4: Create attachments LAST (Pattern #11 + Pattern #12)
    // WebSliderParameterAttachment requires 3 args: (param, relay, nullptr)
    // nullptr is REQUIRED as 3rd arg — missing it = frozen knobs, no error
    // =========================================================================
    for (int i = 0; i < (int)ALL_PARAM_IDS.size(); ++i)
    {
        auto* param = processorRef.parameters.getParameter(ALL_PARAM_IDS[i]);
        if (param != nullptr)
        {
            sliderAttachments.push_back(
                std::make_unique<juce::WebSliderParameterAttachment>(
                    *param, *sliderRelays[i], nullptr
                )
            );
        }
    }

    // Navigate to UI and show
    webView->goToURL(juce::WebBrowserComponent::getResourceProviderRoot());
    addAndMakeVisible(*webView);

    // 1000x620 — wide enough for 11 voice panels + FX section
    setSize(1000, 620);
    setResizable(false, false);
}

//==============================================================================
// Destructor — destruction happens in reverse declaration order automatically:
// sliderAttachments -> webView -> sliderRelays (correct Pattern #11 order)
//==============================================================================
NineONineEditor::~NineONineEditor()
{
}

//==============================================================================
// Resized — WebView fills entire editor
//==============================================================================
void NineONineEditor::resized()
{
    if (webView != nullptr)
        webView->setBounds(getLocalBounds());
}

//==============================================================================
// getResource — Pattern #8: Explicit URL mapping (no dynamic loop)
// BinaryData names are generated by CMake juce_add_binary_data() SOURCES.
// Each URL mapped explicitly to its BinaryData constant.
//==============================================================================
std::optional<juce::WebBrowserComponent::Resource>
NineONineEditor::getResource(const juce::String& url)
{
    auto makeResource = [](const char* data, int size, const juce::String& mimeType)
        -> juce::WebBrowserComponent::Resource
    {
        return {
            std::vector<std::byte>(
                reinterpret_cast<const std::byte*>(data),
                reinterpret_cast<const std::byte*>(data) + size
            ),
            mimeType
        };
    };

    // Root — serve index.html
    if (url == "/" || url == "/index.html")
    {
        return makeResource(BinaryData::index_html,
                            BinaryData::index_htmlSize,
                            "text/html");
    }

    // JUCE JavaScript bridge
    if (url == "/js/juce/index.js")
    {
        return makeResource(BinaryData::index_js,
                            BinaryData::index_jsSize,
                            "text/javascript");
    }

    // Pattern #13: check_native_interop.js MUST be served
    if (url == "/js/juce/check_native_interop.js")
    {
        return makeResource(BinaryData::check_native_interop_js,
                            BinaryData::check_native_interop_jsSize,
                            "text/javascript");
    }

    juce::Logger::writeToLog("NineONine: Resource not found: " + url);
    return std::nullopt;
}
