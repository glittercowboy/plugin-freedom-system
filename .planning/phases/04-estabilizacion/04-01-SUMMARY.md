---
phase: "04-estabilizacion"
plan: "04-01"
subsystem: "build-config"
tags: [cmake, presets, webview2, windows, macos-guardrail]
dependency_graph:
  requires: []
  provides: [CMakePresets.json, GainKnob-WebView2, per-user-VST3-path]
  affects: [plugins/GainKnob, CMakeLists.txt, .gitignore]
tech_stack:
  added: [CMakePresets schema-v3, WebView2 backend opt-in, Ninja Multi-Config]
  patterns: [per-user VST3 install path, #if JUCE_WINDOWS guards]
key_files:
  created: []
  modified:
    - CMakePresets.json
    - plugins/GainKnob/CMakeLists.txt
    - plugins/GainKnob/Source/PluginEditor.cpp
    - CMakeLists.txt
    - .gitignore
decisions:
  - "CMakePresets.json schema v3 (not v6) for cmake 3.22 compatibility"
  - "JUCE_WINDOWS guard wraps WebView2 block — macOS path unaffected"
  - "Per-user VST3 path uses $ENV{LOCALAPPDATA} to avoid UAC elevation requirement"
  - "macos-default preset generator changed from Ninja to Xcode for AU support"
metrics:
  duration: "5 min"
  completed: "2026-04-03"
---

# Phase 4 Plan 01: CMakePresets + GainKnob WebView2 + Per-user VST3 Path Summary

## One-liner
CMakePresets.json upgraded to 3-preset structure (vs2022, ninja-multi, macos-xcode), GainKnob gets WebView2 backend opt-in with #if JUCE_WINDOWS guard, and Windows VST3 default path moved to per-user LOCALAPPDATA.

## Files Changed

### CMakePresets.json (replaced)
- **Before:** 2 configurePresets (`windows-vs2022`, `macos-default` with Ninja generator), 2 buildPresets (no targets)
- **After:** 3 configurePresets + 3 buildPresets with `GainKnob_VST3` target each
  - `windows-vs2022`: VS 17 2022, binaryDir `build/windows-vs2022`, CMAKE_CONFIGURATION_TYPES=Release
  - `windows-ninja-multi`: Ninja Multi-Config, binaryDir `build/windows-ninja-multi`, CMAKE_CONFIGURATION_TYPES=Release
  - `macos-default`: Xcode generator (was Ninja), binaryDir `build/macos-xcode` (was `build/macos-default`)
  - buildPresets: `build-gainknob-vs`, `build-gainknob-ninja`, `build-gainknob-mac`

### plugins/GainKnob/CMakeLists.txt
```cmake
# Added after NEEDS_WEB_BROWSER TRUE:
NEEDS_WEBVIEW2 TRUE
```

### plugins/GainKnob/Source/PluginEditor.cpp
Added `#if JUCE_WINDOWS` block with WebView2 backend inside webView construction:
```cpp
#if JUCE_WINDOWS
    .withBackend (juce::WebBrowserComponent::Options::Backend::webview2)
    .withWinWebView2Options (juce::WebBrowserComponent::Options::WinWebView2{}
        .withUserDataFolder (juce::File::getSpecialLocation (juce::File::tempDirectory)
            .getChildFile ("PluginFreedom-WebView2")))
#endif
```
Added `jassert` after webView construction (also guarded with `#if JUCE_WINDOWS`):
```cpp
jassert (juce::WebBrowserComponent::areOptionsSupported (
    juce::WebBrowserComponent::Options{}.withBackend (juce::WebBrowserComponent::Options::Backend::webview2)));
```

### CMakeLists.txt
```cmake
# Before:
set(JUCE_VST3_DESTINATION "C:/Program Files/Common Files/VST3" ...)
# After:
set(JUCE_VST3_DESTINATION "$ENV{LOCALAPPDATA}/Programs/Common/VST3" ...)
```

### .gitignore
Added:
```
# CMake local overrides
CMakeUserPresets.json
```

## macOS Guardrail Confirmation
- CMakeLists.txt macOS `else()` branch: **not touched** — `/Applications/JUCE` and `~/Library/Audio/Plug-Ins` paths intact
- WebView2 code entirely inside `#if JUCE_WINDOWS` blocks — compiles to zero-op on macOS/Linux
- `macos-default` preset: generator changed from "Ninja" to "Xcode" (correct for AU builds), JUCE_PATH="/Applications/JUCE" preserved
- No bash scripts (.sh) modified

## Deviations from Plan
None — plan executed exactly as written.
