cmake_minimum_required(VERSION 3.22)

# Set deployment target before project
set(CMAKE_OSX_DEPLOYMENT_TARGET "10.13" CACHE STRING "Minimum macOS deployment version")

project(JUCEPlugins VERSION 1.0.0)

# --- Cross-platform JUCE path detection ---
if(WIN32)
    set(JUCE_PATH "C:/SDKs/JUCE" CACHE PATH "Path to JUCE framework")
    set(JUCE_VST3_DESTINATION "$ENV{LOCALAPPDATA}/Programs/Common/VST3" CACHE PATH "VST3 install destination")
    set(JUCE_AU_DESTINATION "" CACHE PATH "AU install destination (macOS only)")
else()
    set(JUCE_PATH "/Applications/JUCE" CACHE PATH "Path to JUCE framework")
    set(JUCE_VST3_DESTINATION "$ENV{HOME}/Library/Audio/Plug-Ins/VST3" CACHE PATH "VST3 install destination")
    set(JUCE_AU_DESTINATION "$ENV{HOME}/Library/Audio/Plug-Ins/Components" CACHE PATH "AU install destination")
endif()

message(STATUS "JUCE path: ${JUCE_PATH}")
message(STATUS "VST3 destination: ${JUCE_VST3_DESTINATION}")
if(NOT WIN32)
    message(STATUS "AU destination: ${JUCE_AU_DESTINATION}")
endif()

# Validate JUCE path
if(NOT EXISTS "${JUCE_PATH}")
    message(FATAL_ERROR
        "JUCE not found at '${JUCE_PATH}'. "
        "Set -DJUCE_PATH=<path> to override."
    )
endif()

# Add JUCE once at root
add_subdirectory(${JUCE_PATH} JUCE)

# Auto-discover plugins
file(GLOB PLUGIN_DIRS "${CMAKE_CURRENT_SOURCE_DIR}/plugins/*")
foreach(PLUGIN_DIR ${PLUGIN_DIRS})
    if(IS_DIRECTORY ${PLUGIN_DIR} AND EXISTS "${PLUGIN_DIR}/CMakeLists.txt")
        add_subdirectory(${PLUGIN_DIR})
    endif()
endforeach()
