cmake_minimum_required(VERSION 3.15)

# Plugin formats: VST3, AU, Standalone
juce_add_plugin(VocalFlow
    COMPANY_NAME "Plugin Freedom System"
    PLUGIN_MANUFACTURER_CODE PrFr
    PLUGIN_CODE VoFl
    FORMATS VST3 AU Standalone
    PRODUCT_NAME "VocalFlow"
    NEEDS_WEB_BROWSER TRUE
)

# Source files
target_sources(VocalFlow
    PRIVATE
        Source/PluginProcessor.cpp
        Source/PluginEditor.cpp
)

# Include paths
target_include_directories(VocalFlow
    PRIVATE
        Source
)

# Required JUCE modules
target_link_libraries(VocalFlow
    PRIVATE
        juce::juce_audio_basics
        juce::juce_audio_devices
        juce::juce_audio_formats
        juce::juce_audio_plugin_client
        juce::juce_audio_processors
        juce::juce_audio_utils
        juce::juce_core
        juce::juce_data_structures
        juce::juce_dsp
        juce::juce_events
        juce::juce_graphics
        juce::juce_gui_basics
        juce::juce_gui_extra
    PUBLIC
        juce::juce_recommended_config_flags
        juce::juce_recommended_lto_flags
        juce::juce_recommended_warning_flags
)

# CRITICAL: Generate JuceHeader.h - must come after target_link_libraries (JUCE 8 requirement)
juce_generate_juce_header(VocalFlow)

# WebView UI Resources (uncommented by gui-agent when WebView UI is integrated)
# juce_add_binary_data(VocalFlow_UIResources
#     SOURCES
#         Source/ui/public/index.html
#         Source/ui/public/js/juce/index.js
#         Source/ui/public/js/juce/check_native_interop.js
# )
#
# target_link_libraries(VocalFlow
#     PRIVATE
#         VocalFlow_UIResources
# )

# Compile definitions
target_compile_definitions(VocalFlow
    PUBLIC
        JUCE_VST3_CAN_REPLACE_VST2=0
)

# WebView support (uncommented by gui-agent when WebView UI is integrated)
# target_compile_definitions(VocalFlow
#     PUBLIC
#         JUCE_WEB_BROWSER=1
#         JUCE_USE_CURL=0
# )
