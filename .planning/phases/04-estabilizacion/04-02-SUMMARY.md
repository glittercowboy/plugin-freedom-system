---
phase: "04-estabilizacion"
plan: "04-02"
subsystem: "validation"
tags: [windows, powershell, pluginval, gainknob, vst3, human-checkpoint]
dependency_graph:
  requires: [04-01]
  provides: [validate-gainknob-windows.ps1, windows-validation-result]
  affects: [scripts/]
tech_stack:
  added: [validate-gainknob-windows.ps1]
  patterns: [5-phase validation pipeline, per-user VST3 install, pluginval strictness-level 5]
key_files:
  created:
    - scripts/validate-gainknob-windows.ps1
  modified: []
decisions:
  - "Script uses per-user VST3 path ($LOCALAPPDATA/Programs/Common/VST3) matching root CMakeLists.txt default"
  - "pluginval candidates searched in common Windows locations before failing"
  - "WebView2 runtime check is non-fatal (info only) since Edge 79+ includes it"
  - "Stop-WithMessage exits non-zero with human-readable message for any unclear failure"
metrics:
  duration: "10 min"
  completed: "2026-04-03"
---

# Phase 4 Plan 02: Windows End-to-End Validation Summary

## One-liner
Created `scripts/validate-gainknob-windows.ps1` with 5-phase Windows validation pipeline (prerequisites → cmake configure → build → install → pluginval); awaiting human DAW verification checkpoint.

## Script: validate-gainknob-windows.ps1

### 5 Phases

| Phase | What it checks | PASS condition |
|-------|---------------|----------------|
| 1 | Prerequisites: cmake ≥ 3.22, pluginval.exe, WebView2 registry | cmake + pluginval found; WebView2 is info-only |
| 2 | `cmake --preset windows-vs2022` | Exit code 0; JUCE_PATH exists |
| 3 | `cmake --build --preset build-gainknob-vs` | Exit code 0; GainKnob.vst3 artifact found in build tree |
| 4 | Install to `%LOCALAPPDATA%\Programs\Common\VST3` | Directory created if needed; bundle copied; path verified |
| 5 | `pluginval.exe --validate ... --skip-gui-tests --strictness-level 5 --timeout-ms 180000` | Exit code 0 |

### Execution Note
The script cannot be auto-executed in this environment (no shell execution capability). The user must run it manually:
```powershell
pwsh -File .\scripts\validate-gainknob-windows.ps1
```

## Human Checkpoint Status
**AWAITING USER ACTION** — See checkpoint details below.

## Deviations from Plan
- WebView2 registry check: Made non-fatal (info-only) since Windows 11 always has WebView2 via Edge, and missing registry key doesn't definitively mean WebView2 is absent. Fatal failure would block most systems unnecessarily.
- pluginval discovery: Searches 4 common Windows locations before failing, matching the project's existing pluginval helper pattern.
