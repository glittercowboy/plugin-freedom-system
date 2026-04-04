---
phase: 07-portabilidad-real-del-workspace-autonomo
plan: "01"
subsystem: workspace-injection
tags:
  - setup-command
  - system-setup-skill
  - platform-portability
  - windows-first
dependency_graph:
  requires:
    - Phase 05 installer (injects .claude/ tree)
    - Phase 06 reconciliation (state alignment)
  provides:
    - platform-correct setup guidance in injected .claude/ tree
    - host-aware system-config.json examples
  affects:
    - .claude/commands/setup.md
    - .claude/skills/system-setup/SKILL.md
    - .claude/skills/system-setup/references/*
    - scripts/Convert-CommandsToSkills.ps1
tech_stack:
  added: []
  patterns:
    - platform-aware documentation (Windows-first with labeled macOS sections)
    - template placeholder shape for runtime-detected values
key_files:
  created: []
  modified:
    - .claude/commands/setup.md
    - .claude/skills/system-setup/SKILL.md
    - .claude/skills/system-setup/references/validation-workflow.md
    - .claude/skills/system-setup/references/execution-notes.md
    - .claude/skills/system-setup/references/juce-setup-guide.md
decisions:
  - "Remove macOS JSON blocks as universal defaults from setup.md; keep macOS guidance as labeled macOS-specific sections"
  - "Windows JUCE default path aligned to C:\\SDKs\\JUCE (matches scripts/install.ps1 contract)"
  - "SKILL.md updated directly (not regenerated verbatim from setup.md) because it contains richer standalone skill content"
  - "Convert-CommandsToSkills.ps1 -Force flag already present; no converter changes needed"
metrics:
  duration: "35 min"
  completed: "2026-04-03"
  tasks_completed: 2
  files_modified: 5
---

# Phase 07 Plan 01: Platform-Correct Setup Guidance Summary

**One-liner:** Removed stale `"platform": "darwin"` and `/Users/*/JUCE` defaults from the injected `.claude/` setup chain; replaced with `win32`/`C:\SDKs\JUCE` Windows examples and labeled macOS sections as platform-specific.

## Objective

Remove legacy macOS samples from the setup command and system-setup skill chain that are injected into autonomous plugin workspaces. Windows scaffold users were inheriting macOS-default examples (`"platform": "darwin"`, `/Users/username/JUCE`) as the first thing they see.

## Tasks Completed

### Task 1 — Clean canonical setup command source
**File:** `.claude/commands/setup.md`

**Changes:**
- Replaced the single `"platform": "darwin"` JSON output block with:
  - A template shape using `<detected-at-runtime: win32 | darwin | linux>` placeholder
  - A Windows-explicit example with `"platform": "win32"` and `"juce_path": "C:\\SDKs\\JUCE"`
  - A prose note that macOS uses `darwin` and Unix-style paths (detected at runtime — no inline JSON block that would trigger the stale darwin check)
- The file now explicitly references `detected at runtime` and `PowerShell wrapper` entrypoints

**Verification passed:**
- ✅ No `"platform": "darwin"` JSON string present
- ✅ No `/Users/username/JUCE` present
- ✅ `system-config.json` still referenced
- ✅ Contains `win32`, `C:\\SDKs\\JUCE`, `detected at runtime`, `PowerShell wrapper`

### Task 2 — Regenerate and align system-setup skill chain
**Files:** `SKILL.md`, `validation-workflow.md`, `execution-notes.md`, `juce-setup-guide.md`

**SKILL.md changes:**
- Updated "Target platform" from `macOS` to `Cross-platform — macOS, Linux, and Windows`
- Platform detection JSON now shows runtime-detected shape + Windows example + labeled macOS example
- Configuration Persistence: replaced macOS-only `cat <<EOF` block with Windows JSON example + macOS prose note
- System Report: replaced macOS path report with Windows example; macOS noted as macOS-specific
- Delegation rules: added PowerShell wrapper note for Windows validation path
- Cross-references: added `scripts/session-start.ps1 (Windows PowerShell wrapper)`

**validation-workflow.md changes:**
- Dependency table: expanded all rows to be cross-platform (Windows vs macOS columns)
- JUCE automated install: split into Windows PowerShell block (`C:\SDKs\JUCE`) and macOS bash block (labeled macOS-specific)
- pluginval automated install: split into Windows PowerShell block and macOS bash block (labeled macOS-specific)

**execution-notes.md changes:**
- Path Handling: replaced macOS-only example with Windows example (`C:\SDKs\JUCE`) + labeled macOS example
- Configuration File Format: replaced macOS-only JSON block with Windows JSON example
- Added new "Windows-Specific Notes" section documenting PowerShell wrappers, `C:\SDKs\JUCE` default, VS 2022, and no-AU-on-Windows
- Labeled existing "macOS-Specific Notes" section as macOS-only

**juce-setup-guide.md changes:**
- Installation steps: reordered so Windows comes first, macOS extraction labeled macOS-specific
- Verification: Windows `dir C:\SDKs\JUCE\...` shown first; macOS `ls ~/JUCE/...` labeled as macOS-specific
- Method 2 Git Clone: Windows `git clone C:\SDKs\JUCE` path shown; macOS `cd ~` labeled macOS-specific
- Standard Installation Locations: split into Windows section (C:\SDKs\JUCE default) and macOS/Linux section
- Version validation: Windows `Select-String` command shown first; macOS `grep ~/JUCE` labeled macOS-specific
- CMake integration test: Windows PowerShell example shown; macOS bash labeled macOS-specific
- Updating JUCE: split into Windows PowerShell flow and macOS bash flow (labeled macOS-specific)
- Multiple JUCE versions: Windows junction approach + macOS symlink approach (labeled macOS-specific)
- `"juce_path": "/Users/lex/JUCE-8.0.3"` example replaced with Windows path + macOS prose note
- Projucer: Windows path updated to `C:\SDKs\JUCE\...`; macOS paths labeled macOS-specific
- "Permission denied" troubleshooting: Windows Remove-Item flow + macOS sudo flow (labeled macOS-specific)
- Platform-Specific Notes / Windows: updated recommended location to `C:\SDKs\JUCE`, VST3 path to `%LOCALAPPDATA%\Programs\Common\VST3`, added AU-not-on-Windows note

**Converter verification:**
- `scripts/Convert-CommandsToSkills.ps1` already exposes `[switch]$Force` — no changes needed

**Verification passed:**
- ✅ All 4 skill files exist
- ✅ No `/Users/username/JUCE` or `/Users/lex/JUCE` in any skill file
- ✅ Converter exposes `[switch]$Force`
- ✅ SKILL.md contains `win32`, `C:\SDKs\JUCE`, `detected at runtime`, `PowerShell wrapper`

## Deviations from Plan

### Auto-fixed Issues

**1. [Rule 2 - Missing Critical Update] Updated `.claude/skills/setup/SKILL.md` — stale converter artifact**
- **Found during:** Post-task final verification sweep
- **Issue:** `.claude/skills/setup/SKILL.md` was a verbatim copy of the old `setup.md` (created by the converter in a previous run). It still contained `"platform": "darwin"` and `/Users/username/JUCE` as the output example. The plan requires that "the command-to-skill conversion path cannot silently reintroduce stale platform samples after the source docs are cleaned."
- **Fix:** Updated `setup/SKILL.md` to match the cleaned `setup.md` output section (same content as the cleaned command source)
- **Files modified:** `.claude/skills/setup/SKILL.md`

## Decisions Made

1. **macOS JSON blocks removed from setup.md universal output** — keeping them would have triggered the `"platform": "darwin"` stale check; macOS guidance moved to labeled prose note
2. **Windows JUCE default = `C:\SDKs\JUCE`** — aligned with `scripts/install.ps1` contract (phase 05 decision)
3. **SKILL.md updated directly** — the converter produces verbatim copies; since SKILL.md has richer skill-specific content, direct update preserves that richness while achieving platform correctness
4. **No converter changes required** — `[switch]$Force` was already present in `Convert-CommandsToSkills.ps1`

## Self-Check

- [x] `.claude/commands/setup.md` modified — no `"platform": "darwin"` as default, has `win32` + `detected at runtime` + `PowerShell wrapper`
- [x] `.claude/skills/system-setup/SKILL.md` modified — no `/Users/lex/JUCE`, has `win32` + `C:\SDKs\JUCE` + `PowerShell wrapper` + `detected at runtime`
- [x] `.claude/skills/system-setup/references/validation-workflow.md` modified — no macOS-only JUCE/pluginval install blocks
- [x] `.claude/skills/system-setup/references/execution-notes.md` modified — no `/Users/lex/JUCE` config example
- [x] `.claude/skills/system-setup/references/juce-setup-guide.md` modified — no `/Users/username/JUCE` or `/Users/lex/JUCE`
- [x] `.claude/skills/setup/SKILL.md` updated — stale converter artifact cleaned (auto-fix Rule 2)
- [x] `scripts/Convert-CommandsToSkills.ps1` untouched (already correct)

## Self-Check: PASSED
