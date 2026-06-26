cmake_minimum_required(VERSION 3.22)
project(FAT VERSION 2.0.2)

# JUCE path
set(JUCE_PATH "$ENV{JUCE_PATH}")
if(NOT JUCE_PATH)
    set(JUCE_PATH "/Users/Shared/JUCE")
endif()
add_subdirectory(${JUCE_PATH} JUCE)

juce_add_plugin(FAT
    COMPANY_NAME "Apollo Records"
    BUNDLE_ID "com.apollorecplugins.FAT"
    PLUGIN_MANUFACTURER_CODE Aprc
    PLUGIN_CODE FAt1
    FORMATS VST3 AU
    PRODUCT_NAME "FAT"
    IS_SYNTH TRUE
    NEEDS_MIDI_INPUT TRUE
    NEEDS_WEB_BROWSER TRUE
)

target_sources(FAT PRIVATE
    Source/PluginProcessor.cpp
    Source/PluginEditor.cpp
)

juce_add_binary_data(FAT_UIResources SOURCES
    Source/ui/public/index.html
    Source/ui/public/js/juce/index.js
    Source/ui/public/js/juce/check_native_interop.js
    Source/ui/public/samples/pinz_808.wav
    Source/ui/public/samples/careful_808.wav
    Source/ui/public/samples/ken_808.wav
    Source/ui/public/samples/morning_808.wav
    Source/ui/public/samples/teeth_808.wav
)

target_link_libraries(FAT
    PRIVATE
        FAT_UIResources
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

# CRITICAL: After target_link_libraries
juce_generate_juce_header(FAT)

target_compile_definitions(FAT
    PUBLIC
        JUCE_WEB_BROWSER=1
        JUCE_USE_CURL=0
        JUCE_VST3_CAN_REPLACE_VST2=0
)
