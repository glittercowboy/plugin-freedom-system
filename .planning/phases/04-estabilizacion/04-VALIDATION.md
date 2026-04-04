---
phase: 4
slug: estabilizacion
status: draft
nyquist_compliant: true
wave_0_complete: true
created: 2026-04-03
---

# Phase 4 — Validation Strategy

> Per-phase validation contract for feedback sampling during execution.

---

## Test Infrastructure

| Property | Value |
|----------|-------|
| **Framework** | Scripted smoke checks + pluginval + static rg audit |
| **Config file** | `CMakePresets.json` (created by Wave 1) |
| **Quick run command** | `pwsh -File .\scripts\build-plugin.ps1 GainKnob --dry-run` |
| **Full Windows smoke** | `pwsh -File .\scripts\validate-gainknob-windows.ps1` |
| **macOS regression check** | `rg -n "build-and-install.sh" .planning/phases/04-estabilizacion/04-04-SUMMARY.md` |
| **Estimated runtime** | ~5-10 minutes (pluginval dominates) |

---

## Sampling Rate

- **After every task commit:** Run `rg -n "/Applications/JUCE|/Users/lexchristopherson" troubleshooting/ .claude/` (zero-hit check)
- **After every plan wave:** Run `pwsh -File .\scripts\validate-gainknob-windows.ps1`
- **Before `$gsd-verify-work`:** Full Windows smoke must be green + pluginval pass
- **Max feedback latency:** ~180 seconds (pluginval timeout)

---

## Per-Task Verification Map

| Task ID | Plan | Wave | Requirement | Test Type | Automated Command | File Exists | Status |
|---------|------|------|-------------|-----------|-------------------|-------------|--------|
| 04-01-T1 | 01 | 1 | Tarea 4.1 | static | `rg "NEEDS_WEBVIEW2" plugins/GainKnob/CMakeLists.txt` | ❌ Wave 0 | ⬜ pending |
| 04-01-T2 | 01 | 1 | Tarea 4.1 | static | `rg "Backend::webview2" plugins/GainKnob/Source/PluginEditor.cpp` | ❌ Wave 0 | ⬜ pending |
| 04-02-T1 | 02 | 2 | Tarea 4.1 | smoke/integration | `pwsh -File .\scripts\validate-gainknob-windows.ps1` | ❌ Wave 0 | ⬜ pending |
| 04-02-T2 | 02 | 2 | Tarea 4.1 | manual | Human checkpoint (DAW load verification) | N/A | ⬜ pending |
| 04-03-T1 | 03 | 1 | Tarea 4.2 | static | `rg -n "/Applications/JUCE\|/Users/lexchristopherson\|~/Library/Audio/Plug-Ins" troubleshooting/` | ✅ | ⬜ pending |
| 04-03-T2 | 03 | 1 | Tarea 4.2 | static | `rg -n "/Applications/JUCE\|/Users/lexchristopherson" .claude/` | ✅ | ⬜ pending |
| 04-04-T1 | 04 | 3 | Tarea 4.3 | static audit | `diff <(git show HEAD:scripts/build-and-install.sh) scripts/build-and-install.sh` | ✅ | ⬜ pending |

*Status: ⬜ pending · ✅ green · ❌ red · ⚠️ flaky*

---

## Wave 0 Requirements

- [ ] `CMakePresets.json` — does not exist yet; created by Plan 04-01 Task 1
- [ ] `scripts/validate-gainknob-windows.ps1` — does not exist yet; created by Plan 04-02 Task 1
- [ ] `NEEDS_WEBVIEW2 TRUE` in `plugins/GainKnob/CMakeLists.txt` — added by Plan 04-01 Task 2
- [ ] `Backend::webview2` in `plugins/GainKnob/Source/PluginEditor.cpp` — added by Plan 04-01 Task 2

*These are not test stubs — they are the deliverables of Wave 1 that enable Wave 2 validation.*

---

## Manual-Only Verifications

| Behavior | Requirement | Why Manual | Test Instructions |
|----------|-------------|------------|-------------------|
| GainKnob loads and knobs function in DAW | Tarea 4.1 | Requires a Windows DAW host (Reaper, FL Studio, etc.) | Open DAW, scan for VST3, load GainKnob, move GAIN/PAN/FILTER knobs, confirm UI updates. Type "approved" to close checkpoint. |
| macOS workflow not regressed | Tarea 4.3 | No macOS machine available | Static audit only: confirm bash scripts unmodified, checklist created. Active macOS test deferred per CONTEXT.md. |

---

## Validation Sign-Off

- [ ] All tasks have `<automated>` verify or Wave 0 dependencies
- [ ] Sampling continuity: no 3 consecutive tasks without automated verify
- [ ] Wave 0 covers all MISSING references
- [ ] No watch-mode flags
- [ ] Feedback latency < 180s
- [ ] `nyquist_compliant: true` set in frontmatter

**Approval:** pending
