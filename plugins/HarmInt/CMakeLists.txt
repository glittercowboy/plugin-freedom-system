cmake_minimum_required(VERSION 3.15)

# Plugin formats: AU is macOS-only; VST3 and Standalone are cross-platform
if(WIN32)
    set(HARMINT_FORMATS VST3 Standalone)
else()
    set(HARMINT_FORMATS VST3 AU Standalone)
endif()

juce_add_plugin(HarmInt
    COMPANY_NAME "YourCompany"
    PLUGIN_MANUFACTURER_CODE YOUR
    PLUGIN_CODE HARM
    FORMATS ${HARMINT_FORMATS}
    IS_SYNTH FALSE
    NEEDS_MIDI_INPUT TRUE
    NEEDS_MIDI_OUTPUT FALSE
    PRODUCT_NAME "HarmInt"
)

target_sources(HarmInt
    PRIVATE
        Source/PluginProcessor.cpp
        Source/PluginEditor.cpp
        Source/YinPitchDetector.cpp
        Source/ScaleIntervalEngine.cpp
        Source/PhaseVocoder.cpp
)

target_include_directories(HarmInt
    PRIVATE
        Source
)

target_link_libraries(HarmInt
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

juce_generate_juce_header(HarmInt)

target_compile_definitions(HarmInt
    PUBLIC
        JUCE_VST3_CAN_REPLACE_VST2=0
)
