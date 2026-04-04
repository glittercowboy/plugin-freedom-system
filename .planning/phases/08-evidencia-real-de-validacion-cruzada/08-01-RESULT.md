---
checkpoint: windows-daw
plan: 08-01
date: 2026-04-03
status: pass
---

# Windows DAW Checkpoint - Evidence Record

## Host
- OS: Windows
- Machine: DESKTOP-ONVB1PV
- PowerShell: 7.5.5
- CMake: cmake version 4.2.1
- pluginval: C:\Users\Facu\AppData\Local\Programs\pluginval\pluginval.exe

## Validation Script Output

```text
=== Phase 1: Prerequisites ===
  [PASS] cmake cmake version 4.2.1
  [PASS] pluginval found: C:\Users\Facu\AppData\Local\Programs\pluginval\pluginval.exe
  [PASS] WebView2 Runtime detected in registry
  [PASS] Phase 1 complete

=== Phase 2: CMake Configure (windows-vs2022) ===
  [PASS] cmake --preset windows-vs2022 succeeded

=== Phase 3: Build GainKnob_VST3 (build-gainknob-vs) ===
  [PASS] VST3 artifact found:
  D:\ProyectosDesarrollo\plugin-freedom-system\build\windows-vs2022\plugins\GainKnob\GainKnob_artefacts\Release\VST3\GainKnob.vst3

=== Phase 4: Install GainKnob.vst3 ===
  [PASS] Installed:
  C:\Users\Facu\AppData\Local\Programs\Common\VST3\GainKnob.vst3

=== Phase 5: pluginval validation ===
  [PASS] pluginval --skip-gui-tests PASSED

============================================================
VALIDATION COMPLETE

  Phase 1 (Prerequisites):  PASS
  Phase 2 (Configure):      PASS
  Phase 3 (Build):          PASS
  Phase 4 (Install):        PASS
  Phase 5 (pluginval):      PASS
```

## Script Exit Code

Exit Code: 0

## Phase Summary Table

| Phase | Status |
|-------|--------|
| 1 Prerequisites | PASS |
| 2 Configure | PASS |
| 3 Build | PASS |
| 4 Install | PASS |
| 5 pluginval | PASS |

## Installed VST3 Path

- Validation run path: `C:\Users\Facu\AppData\Local\Programs\Common\VST3\GainKnob.vst3`
- Current standard install path after platform correction: `C:\Program Files\Common Files\VST3\GainKnob.vst3`
- Current standard install confirmed: YES

## pluginval Evidence

- Command class: `pluginval.exe --validate <GainKnob.vst3> --skip-gui-tests --strictness-level 5 --timeout-ms 180000`
- Result: PASS
- pluginval exit code: 0

## DAW Verification

- DAW: Ableton Live 12
- GainKnob found after rescan: yes
- Plugin window opened: yes
- GAIN knob responds: yes
- PAN knob responds: yes
- FILTER knob responds: yes
- Visual issues: none
- Screenshot: not taken
- Notes:
  Initial host validation exposed a DSP regression: the default center pan attenuated the signal by about 2 dB (`-5 dB` peaks became about `-7 dB`).
  Root cause was constant-power panning in the neutral state. The DSP was corrected to use unity gain at center pan, the VST3 was reinstalled, and the user re-tested in Ableton Live 12. Final retest result: "testeado y anda perfecto".

## Verdict

Tarea 4.1 SATISFIED.

- `validate-gainknob-windows.ps1` passed all 5 phases
- pluginval passed with exit code 0
- GainKnob loaded correctly in Ableton Live 12
- All three knobs functioned in host
- The one runtime issue found during host testing was investigated, fixed, documented in troubleshooting, reinstalled, and revalidated successfully
