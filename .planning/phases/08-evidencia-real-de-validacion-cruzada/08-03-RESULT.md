---
checkpoint: macos-non-regression
plan: 08-03
date: 2026-04-03
status: waived
---

# macOS Non-Regression - Waiver Record

## Decision

Phase 8 plan `08-03` was not executed on real macOS hardware because no Mac host was available during this validation cycle.

This artifact records an explicit waiver requested by the repository owner so Phase 8 can be closed administratively without fabricating macOS runtime evidence.

## Scope Not Executed

The following runtime validations remain unperformed:

- `cmake --preset macos-default` on macOS
- `cmake --build` for `GainKnob` on macOS
- `pluginval` validation for `GainKnob.vst3` on macOS
- optional AU validation for `GainKnob.component`

## Evidence Available Instead

- Windows DAW validation completed and documented in `08-01-RESULT.md`
- Real-host installer bootstrap completed and documented in `08-02-RESULT.md`
- Prior static macOS guard review already exists from Phase 4 plan `04-04`
- Root `CMakeLists.txt` macOS branch remains separate from Windows-specific configuration
- `PluginEditor.cpp` keeps WebView2 backend configuration inside `#if JUCE_WINDOWS`

## Risk Acceptance

`Tarea 4.3` is not satisfied by runtime proof in this milestone closeout.

Accepted risk:
- Windows portability work may still hide a macOS configure/build/runtime regression that has not been exercised on host hardware.

Owner decision:
- Close Phase 8 without macOS runtime evidence due to unavailable hardware.

## Recommendation

When macOS hardware becomes available, run the original `08-03-PLAN.md` flow and replace this waiver with a real evidence record.
