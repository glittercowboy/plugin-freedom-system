# Phase 8 Research: Evidencia Real de Validación Cruzada

**Gathered:** 2026-04-03
**Phase:** 08-evidencia-real-de-validacion-cruzada
**Plans:** 3 (08-01, 08-02, 08-03)

---

## 1. State of `scripts/validate-gainknob-windows.ps1` (for Plan 08-01)

### What it does
Five-phase pipeline (from 04-02-SUMMARY.md and plan inspection):

| Phase | Check | PASS condition |
|-------|-------|----------------|
| 1 | Prerequisites: cmake ≥ 3.22, pluginval.exe, WebView2 registry | cmake + pluginval found; WebView2 = info-only (non-fatal) |
| 2 | `cmake --preset windows-vs2022` | Exit code 0; JUCE_PATH exists |
| 3 | `cmake --build --preset build-gainknob-vs` | Exit code 0; GainKnob.vst3 found in build tree |
| 4 | Install to `%LOCALAPPDATA%\Programs\Common\VST3` | Directory created if needed; bundle copied |
| 5 | `pluginval.exe --validate ... --skip-gui-tests --strictness-level 5 --timeout-ms 180000` | Exit code 0 |

### Current status
- Script exists and was created in Plan 04-02.
- **DAW human checkpoint is still pending** — the blocking gate was never completed (04-02-SUMMARY says "AWAITING USER ACTION").
- The script itself is believed to be correct; pluginval pass was claimed for the automated portions (04-02-SUMMARY states "validate-gainknob-windows.ps1 created", implying script runs, but human DAW verification remains open).
- Install path uses `$env:LOCALAPPDATA\Programs\Common\VST3` — matches root CMakeLists.txt default for Windows.

### Impact on Plan 08-01
- No changes to the script are needed — it can be run as-is.
- Plan 08-01 = run the script → capture full output → complete the blocking human DAW checkpoint → write 08-01-RESULT.md.
- **Risk:** If a phase fails (e.g., pluginval can't find GainKnob.vst3), the plan stops per failure protocol.

---

## 2. State of `scripts/install.ps1` (for Plan 08-02)

### JUCE provisioning logic
The previous real-host run (05-REALHOST-EVIDENCE.md) failed here:
- JUCE was absent at `C:\SDKs\JUCE` (the installer's default Windows path).
- The installer tried to create `C:\SDKs` with elevation (`Start-Process -Verb RunAs -Wait -PassThru`).
- Elevation was canceled → installer exited with code 1.
- `setup-sharing.ps1`, scaffold generation, and final configure were **never reached**.

If JUCE is now present at `C:\SDKs\JUCE`, the JUCE preflight will skip provisioning entirely and proceed to the next step.

### What happens when JUCE is present
1. `Git preflight` → already satisfied (git 2.47.1 present)
2. `CMake preflight` → already satisfied (cmake 4.2.1 present)
3. `Build toolchain preflight` → already satisfied (VS 2022 present)
4. `JUCE preflight` → if `C:\SDKs\JUCE` exists, skip provisioning; proceed
5. `setup-sharing.ps1` → runs Codex junctions, Copilot config, Gemini probe
6. Plugin scaffold → creates `plugins/<PluginName>/` with CMakeLists.txt, .claude/, .gemini/, PLUGINS.md
7. Final `cmake --preset windows-vs2022` on the new plugin → this is the configure evidence

### Install command (NonInteractive mode)
```powershell
pwsh -NoProfile -File .\scripts\install.ps1 -NonInteractive -PluginName EvidenceBootstrap0802 -CompanyName EvidenceLab -PluginType Effect
```

### Impact on Plan 08-02
- **Precondition check required:** Verify `C:\SDKs\JUCE` exists before running install.ps1.
- If JUCE is absent, the plan must handle it (offer the user instructions to clone JUCE first rather than failing silently).
- The evidence needed = terminal output showing `cmake --preset windows-vs2022` completing with exit code 0.
- Note: The installer creates `plugins/EvidenceBootstrap0802/` — this scaffold should be deleted after the evidence run to avoid cluttering the repo, OR the plan should note it as a disposable artefact.

---

## 3. macOS Non-Regression (Plan 08-03)

### What's needed
- macOS machine (not available to Claude — human-gated entirely)
- CMake configure preset: `macos-default` (from CMakePresets.json)
- CMake build preset: `build-gainknob-mac` (confirmed from CMakePresets.json)
- Build GainKnob → run pluginval from build artifact path (no install step needed) → exit 0

### macOS regression checklist (troubleshooting/patterns/macos-regression-checklist.md)
A 7-step procedure exists. Key steps:
1. Clone / pull latest main on macOS
2. `cmake --preset macos-default` (or equivalent)
3. `cmake --build --preset ...` for GainKnob
4. pluginval on the resulting .vst3 and .component (AU)
5. Confirm no macOS-specific paths are broken

### Evidence needed
- Build output (cmake + clang, exit 0)
- pluginval output (exit 0 for VST3 and/or AU)
- macOS version + Xcode version

### Impact on Plan 08-03
- Fully human-gated: Claude writes the RESULT.md once the user provides the evidence.
- Plan must be clear: only VST3 + AU validation needed; not a full integration test.
- **This plan can only close after the user runs it on actual macOS hardware.**

---

## 4. Evidence Artifact Format

Each checkpoint gets its own RESULT.md. Recommended location:
`.planning/phases/08-evidencia-real-de-validacion-cruzada/08-0X-RESULT.md`

### 08-01-RESULT.md structure
```
---
checkpoint: windows-daw
plan: 08-01
date: [DATE]
status: pass | fail
---
# Windows DAW Checkpoint
## Host / ## Validation Script Output / ## DAW Verification / ## pluginval Log (excerpt)
```

### 08-02-RESULT.md structure
```
---
checkpoint: pfs-bootstrap
plan: 08-02
date: [DATE]
status: pass | fail
---
# PFS Bootstrap
## Host / ## Command / ## Execution Trace / ## Configure Output (key section) / ## Evidence Summary
```

### 08-03-RESULT.md structure
```
---
checkpoint: macos-non-regression
plan: 08-03
date: [DATE]
status: pass | fail
---
# macOS Non-Regression
## Host (macOS version, Xcode version) / ## Build Output / ## pluginval Output / ## Verdict
```

---

## 5. Risks and Edge Cases

### Plan 08-01
- **pluginval not in PATH**: The script searches common locations; if not found, phase fails. User may need to add pluginval to PATH.
- **GainKnob.vst3 not built yet**: If no previous build exists, Phase 3 (build) will take several minutes.
- **WebView2 blank page**: The DAW checkpoint might show a blank WebView if Edge WebView2 isn't registered; this is documented in the plan as "optional" check.

### Plan 08-02
- **JUCE absent**: Plan must verify `C:\SDKs\JUCE` exists before proceeding. If absent, provide Git clone instruction and stop.
- **Disposable plugin scaffold**: Running install.ps1 will create `plugins/EvidenceBootstrap0802/`. The plan should note this is evidence-only and can be cleaned up after.
- **sharing.ps1 may prompt**: The Gemini probe in setup-sharing.ps1 may emit warnings; these are non-fatal.

### Plan 08-03
- **macOS not available to Claude**: All tasks are human-gated. Plan must be crystal clear about what the user must do and what output to paste.
- **AU format test**: The macOS run should test both VST3 and AU (since AU is macOS-only and the WIN32 guard only excludes it on Windows).
- **JUCE path on macOS**: Default is `/Applications/JUCE`. If it's elsewhere, user must set `JUCE_PATH` in cmake.

---

## 6. Dependency Order

08-01 → 08-02 → 08-03 (sequential, failure in any stops the phase)

---

*Research completed from file inspection: validate-gainknob-windows.ps1, 04-02-SUMMARY.md, 05-REALHOST-EVIDENCE.md, 08-CONTEXT.md, ROADMAP.md, REQUIREMENTS.md*
