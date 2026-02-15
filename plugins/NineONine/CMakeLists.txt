cmake_minimum_required(VERSION 3.22)
project(NineONine VERSION 1.0.0)

# JUCE path
set(JUCE_PATH "/Users/benlopez/JUCE")
add_subdirectory(${JUCE_PATH} ${CMAKE_BINARY_DIR}/JUCE EXCLUDE_FROM_ALL)

juce_add_plugin(NineONine
    COMPANY_NAME "PluginFreedom"
    PLUGIN_MANUFACTURER_CODE Plfr
    PLUGIN_CODE NiON
    FORMATS VST3 AU Standalone
    PRODUCT_NAME "NineONine"
    IS_SYNTH TRUE
    NEEDS_MIDI_INPUT TRUE
    NEEDS_WEB_BROWSER TRUE
)

juce_add_binary_data(NineONine_UIResources
    SOURCES
        Source/ui/public/index.html
        Source/ui/public/js/juce/index.js
        Source/ui/public/js/juce/check_native_interop.js
)

target_sources(NineONine
    PRIVATE
        Source/PluginProcessor.cpp
        Source/PluginEditor.cpp
)

target_include_directories(NineONine
    PRIVATE
        Source
)

target_link_libraries(NineONine
    PRIVATE
        NineONine_UIResources
        juce::juce_audio_basics
        juce::juce_audio_processors
        juce::juce_audio_utils
        juce::juce_dsp
        juce::juce_gui_basics
        juce::juce_gui_extra
    PUBLIC
        juce::juce_recommended_config_flags
        juce::juce_recommended_lto_flags
        juce::juce_recommended_warning_flags
)

# CRITICAL PATTERN 1: Must come after target_link_libraries, before target_compile_definitions
juce_generate_juce_header(NineONine)

target_compile_definitions(NineONine
    PUBLIC
        JUCE_WEB_BROWSER=1
        JUCE_USE_CURL=0
        JUCE_VST3_CAN_REPLACE_VST2=0
)
