---
status: testing
phase: 01-cimientos(infraestructura)
source: [01-01-SUMMARY.md]
started: 2026-04-02T21:32:51Z
updated: 2026-04-02T21:32:51Z
---

## Current Test
<!-- OVERWRITE each test - shows where we are -->

number: 2
name: Dynamic destination variables (VST3 + AU)
expected: |
  Root CMakeLists.txt defines JUCE_VST3_DESTINATION and JUCE_AU_DESTINATION as CACHE
  variables. A single override point exists at root level instead of per-plugin.
awaiting: user response

## Tests

### 1. Cross-platform JUCE_PATH in root CMakeLists.txt
expected: Root CMakeLists.txt defines JUCE_PATH as a CACHE variable with OS-specific defaults (C:/SDKs/JUCE on Windows, /Applications/JUCE on macOS). No hardcoded path remains. If JUCE_PATH does not exist, CMake emits FATAL_ERROR with override hint.
result: pass

### 2. Dynamic destination variables (VST3 + AU)
expected: Root CMakeLists.txt defines JUCE_VST3_DESTINATION and JUCE_AU_DESTINATION as CACHE variables. A single override point exists at root level instead of per-plugin.
result: [pending]

### 3. setup-windows.ps1 environment validator
expected: Running scripts/setup-windows.ps1 checks for cmake, git, and JUCE presence. It optionally generates a Visual Studio 2022 CMake cache. Running with -SkipCmakeGen skips the generation step (for lightweight CI checks).
result: [pending]

### 4. WIN32-conditional AU exclusion in GainKnob
expected: plugins/GainKnob/CMakeLists.txt uses a conditional format list: VST3 + Standalone on Windows, adding AU on macOS. AU is not listed unconditionally.
result: [pending]

### 5. WIN32-conditional AU exclusion in DriveVerb
expected: plugins/DriveVerb/CMakeLists.txt uses the same conditional format pattern as GainKnob: VST3 + Standalone on Windows, AU added only on macOS.
result: [pending]

## Summary

total: 5
passed: 1
issues: 0
pending: 4
skipped: 0

## Gaps

[none yet]
