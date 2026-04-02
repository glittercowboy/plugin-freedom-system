---
phase: 01-cimientos(infraestructura)
plan: "01"
subsystem: infra
tags: [cmake, juce, cross-platform, windows, powershell, vst3, au]

requires: []
provides:
  - Cross-platform JUCE_PATH with OS-detection in root CMakeLists.txt
  - Dynamic JUCE_VST3_DESTINATION and JUCE_AU_DESTINATION cache variables
  - Windows environment validation script (setup-windows.ps1)
  - WIN32-conditional plugin format lists excluding AU on Windows
affects:
  - 02-automatizacion
  - 03-agentes
  - any phase that involves building or configuring plugins

tech-stack:
  added: []
  patterns:
    - "OS-conditional CMake CACHE variables for platform-specific paths"
    - "WIN32 guard to exclude macOS-only plugin formats (AU) on Windows"
    - "PowerShell -ErrorActionPreference Stop + param blocks for robust scripts"

key-files:
  created:
    - scripts/setup-windows.ps1
  modified:
    - CMakeLists.txt
    - plugins/GainKnob/CMakeLists.txt
    - plugins/DriveVerb/CMakeLists.txt

key-decisions:
  - "JUCE_PATH default is C:/SDKs/JUCE on Windows and /Applications/JUCE on macOS; overridable via -DJUCE_PATH="
  - "FATAL_ERROR when JUCE_PATH does not exist — build fails early with a clear message instead of cryptic linker errors"
  - "AU format excluded via WIN32 guard in per-plugin CMakeLists rather than a global list — keeps plugin files self-contained"
  - "setup-windows.ps1 accepts -SkipCmakeGen for tool-only checks, making it usable in lightweight CI pre-flights"

patterns-established:
  - "Cross-platform format pattern: set(PLUGIN_FORMATS VST3 Standalone) + else() adds AU"
  - "Root CMakeLists CACHE variable pattern: if(WIN32) ... else() ... endif() before add_subdirectory"

requirements-completed: []

duration: 22min
completed: "2026-04-02"
---

# Phase 01 Plan 01: Cimientos (Infraestructura) Summary

**CMake cross-platform foundation: OS-detected JUCE_PATH, dynamic destination variables, WIN32-conditional AU exclusion in plugins, and a PowerShell environment validator for Windows**

## Performance

- **Duration:** ~22 min
- **Started:** 2026-04-02T18:57:04Z
- **Completed:** 2026-04-02T19:02:03Z
- **Tasks:** 3 (covering 7 sub-tasks: 1.1.1-1.1.3, 1.2.1-1.2.3, 1.3.1-1.3.2)
- **Files modified:** 4

## Accomplishments

- Root `CMakeLists.txt` is now free of hardcoded paths; JUCE location is a CACHE variable with safe OS-specific defaults and an early FATAL_ERROR if missing
- `scripts/setup-windows.ps1` validates cmake, git, and JUCE presence, then optionally generates a Visual Studio 2022 CMake cache — ready for developer onboarding and CI
- `GainKnob` and `DriveVerb` CMakeLists both use conditional format lists that drop AU on Windows, establishing the reusable cross-platform plugin pattern

## Task Commits

Each task was committed atomically:

1. **Task 1: Root CMakeLists.txt cross-platform refactor** - `efc1a44` (feat)
2. **Task 2: setup-windows.ps1 environment validator** - `eac3e1b` (feat)
3. **Task 3: Cross-platform format lists in GainKnob + DriveVerb** - `d5c465e` (feat)

## Files Created/Modified

- `CMakeLists.txt` - OS-detected JUCE_PATH, destination variables, variable-based add_subdirectory
- `scripts/setup-windows.ps1` - Windows pre-requisite checker + CMake cache generator
- `plugins/GainKnob/CMakeLists.txt` - Dynamic GAINKNOB_FORMATS with WIN32 guard
- `plugins/DriveVerb/CMakeLists.txt` - Dynamic DRIVEVERB_FORMATS with WIN32 guard

## Decisions Made

- `JUCE_PATH` defaults to `C:/SDKs/JUCE` on Windows. This matches the config.json `windows.juce_path` intention. Override with `-DJUCE_PATH=<path>` at configure time.
- Added `FATAL_ERROR` with an override hint when `JUCE_PATH` does not exist; prevents silent misconfiguration.
- `JUCE_VST3_DESTINATION` and `JUCE_AU_DESTINATION` are defined at root rather than per-plugin, providing a single override point for install targets.
- Each plugin holds its own format list (not centralized) to keep plugin CMakeLists self-contained and independently maintainable.

## Deviations from Plan

None - plan executed exactly as written.

## Issues Encountered

None.

## User Setup Required

None - no external service configuration required.

## Next Phase Readiness

- Root CMake infrastructure is cross-platform ready; both macOS and Windows configure without manual edits
- `setup-windows.ps1 -SkipCmakeGen` can serve as a lightweight CI environment check
- Other plugins (AutoClip, AngelGrain, etc.) still have hardcoded `FORMATS VST3 AU Standalone` — a future phase may want to apply the WIN32 guard pattern to the full plugin roster

---
*Phase: 01-cimientos(infraestructura)*
*Completed: 2026-04-02*
