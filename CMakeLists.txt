cmake_minimum_required(VERSION 3.22)

# Set deployment target before project
set(CMAKE_OSX_DEPLOYMENT_TARGET "10.13" CACHE STRING "Minimum macOS deployment version")

project(JUCEPlugins VERSION 1.0.0)

# JUCE location and install folders per platform (override with -DJUCE_PATH=...)
if(WIN32)
    set(JUCE_PATH "C:/SDKs/JUCE" CACHE PATH "Path to JUCE framework")
    set(JUCE_VST3_DESTINATION "$ENV{ProgramFiles}/Common Files/VST3" CACHE PATH "VST3 install destination")
else()
    set(JUCE_PATH "/Applications/JUCE" CACHE PATH "Path to JUCE framework")
    set(JUCE_VST3_DESTINATION "$ENV{HOME}/Library/Audio/Plug-Ins/VST3" CACHE PATH "VST3 install destination")
    set(JUCE_AU_DESTINATION "$ENV{HOME}/Library/Audio/Plug-Ins/Components" CACHE PATH "AU install destination")
endif()

if(NOT EXISTS "${JUCE_PATH}/CMakeLists.txt")
    message(FATAL_ERROR "JUCE not found at '${JUCE_PATH}'. Pass -DJUCE_PATH=<path> to override.")
endif()
message(STATUS "JUCE path: ${JUCE_PATH}")

# Add JUCE once at root
add_subdirectory(${JUCE_PATH} JUCE)

# Optional CLAP format via clap-juce-extensions (git clone --recursive https://github.com/free-audio/clap-juce-extensions)
if(WIN32)
    set(CLAP_JUCE_EXTENSIONS_PATH "C:/SDKs/clap-juce-extensions" CACHE PATH "Path to clap-juce-extensions")
else()
    set(CLAP_JUCE_EXTENSIONS_PATH "${CMAKE_CURRENT_SOURCE_DIR}/libs/clap-juce-extensions" CACHE PATH "Path to clap-juce-extensions")
endif()
if(EXISTS "${CLAP_JUCE_EXTENSIONS_PATH}/CMakeLists.txt")
    option(PFS_BUILD_CLAP "Also build every plugin as CLAP (<Plugin>_CLAP targets)" ON)
else()
    set(PFS_BUILD_CLAP OFF)
endif()
if(PFS_BUILD_CLAP)
    add_subdirectory(${CLAP_JUCE_EXTENSIONS_PATH} clap-juce-extensions EXCLUDE_FROM_ALL)
    message(STATUS "CLAP: enabled (${CLAP_JUCE_EXTENSIONS_PATH})")
endif()

# Auto-discover plugins
file(GLOB PLUGIN_DIRS "${CMAKE_CURRENT_SOURCE_DIR}/plugins/*")
foreach(PLUGIN_DIR ${PLUGIN_DIRS})
    if(IS_DIRECTORY ${PLUGIN_DIR} AND EXISTS "${PLUGIN_DIR}/CMakeLists.txt")
        add_subdirectory(${PLUGIN_DIR})
        get_filename_component(PLUGIN_NAME ${PLUGIN_DIR} NAME)
        if(PFS_BUILD_CLAP AND TARGET ${PLUGIN_NAME})
            get_target_property(PLUGIN_IS_SYNTH ${PLUGIN_NAME} JUCE_IS_SYNTH)
            if(PLUGIN_IS_SYNTH)
                set(PLUGIN_CLAP_FEATURES instrument synthesizer)
            else()
                set(PLUGIN_CLAP_FEATURES audio-effect)
            endif()
            string(TOLOWER ${PLUGIN_NAME} PLUGIN_ID)
            clap_juce_extensions_plugin(TARGET ${PLUGIN_NAME}
                CLAP_ID "com.pluginfreedom.${PLUGIN_ID}"
                CLAP_FEATURES ${PLUGIN_CLAP_FEATURES})
        endif()
    endif()
endforeach()
