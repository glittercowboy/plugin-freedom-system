cmake_minimum_required(VERSION 3.22)
project(CUT VERSION 1.0.0)

# JUCE
set(JUCE_PATH "/Users/benlopez/JUCE")
add_subdirectory(${JUCE_PATH} ${CMAKE_BINARY_DIR}/JUCE EXCLUDE_FROM_ALL)

# Plugin formats: VST3, AU, Standalone
juce_add_plugin(CUT
    COMPANY_NAME "BenLopez"
    PLUGIN_MANUFACTURER_CODE BnLz
    PLUGIN_CODE CUTX
    FORMATS VST3 AU Standalone
    PRODUCT_NAME "CUT"
    NEEDS_WEB_BROWSER TRUE
)

# Source files
target_sources(CUT
    PRIVATE
        Source/PluginProcessor.cpp
        Source/PluginEditor.cpp
)

# Include paths
target_include_directories(CUT
    PRIVATE
        Source
)

# Required JUCE modules
target_link_libraries(CUT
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

# CRITICAL: Generate JuceHeader.h (JUCE 8 requirement)
# Must come AFTER target_link_libraries, BEFORE target_compile_definitions
juce_generate_juce_header(CUT)

# Compile definitions
target_compile_definitions(CUT
    PUBLIC
        JUCE_VST3_CAN_REPLACE_VST2=0
)

# WebView UI Resources (uncommented by gui-agent in Stage 3)
# juce_add_binary_data(CUT_UIResources
#     SOURCES
#         Source/ui/public/index.html
#         Source/ui/public/js/juce/index.js
#         Source/ui/public/js/juce/check_native_interop.js
# )
#
# target_link_libraries(CUT
#     PRIVATE
#         CUT_UIResources
# )

# WebView support (uncommented by gui-agent in Stage 3)
# target_compile_definitions(CUT
#     PUBLIC
#         JUCE_WEB_BROWSER=1
#         JUCE_USE_CURL=0
# )
