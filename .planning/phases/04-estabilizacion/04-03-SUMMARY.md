---
phase: "04-estabilizacion"
plan: "04-03"
subsystem: "documentation"
tags: [tokenization, path-portability, docs, troubleshooting, windows]
dependency_graph:
  requires: []
  provides: [tokenized-docs, path-neutral-templates]
  affects: [troubleshooting/, .claude/]
tech_stack:
  added: []
  patterns: [path token substitution, platform-neutral templates]
key_files:
  created: []
  modified:
    - troubleshooting/build-failures/stale-build-after-stage-5-gui-changes-OrganicHats-20251112.md
    - troubleshooting/api-usage/webview-parameter-not-updating-wrong-event-format-JUCE-20251108.md
    - troubleshooting/api-usage/webview-es6-module-loading-frozen-knobs-lushverb-20251111.md
    - troubleshooting/gui-issues/webview-knobs-frozen-multiple-causes-TapeAge-20251111.md
    - troubleshooting/patterns/juce8-critical-patterns.md
    - troubleshooting/validation-problems/vst3-invalid-signature-plugin-cache-FlutterVerb-20251111.md
    - .claude/system-config.json
    - .claude/utils/sync-brief-from-mockup.sh
    - .claude/hooks/SessionStart.sh
    - .claude/skills/system-setup/assets/system-check.sh
    - .claude/skills/system-setup/references/juce-setup-guide.md
    - .claude/skills/aesthetic-dreaming/references/test-preview-protocol.md
    - .claude/skills/aesthetic-dreaming/references/file-generation.md
    - .claude/commands/package.md
    - .claude/commands/destroy.md
    - .claude/preferences-README.md
    - .claude/skills/build-automation/SKILL.md
    - .claude/skills/destroy/SKILL.md
    - .claude/skills/package/SKILL.md
    - .claude/skills/plugin-packaging/SKILL.md
    - .claude/skills/plugin-packaging/assets/readme-template.txt
    - .claude/skills/plugin-packaging/references/pkg-creation.md
    - .claude/skills/plugin-lifecycle/SKILL.md
    - .claude/skills/plugin-lifecycle/references/installation-process.md
    - .claude/skills/plugin-lifecycle/references/uninstallation-process.md
    - .claude/skills/plugin-lifecycle/references/mode-4-destroy.md
    - .claude/skills/plugin-lifecycle/references/error-handling.md
    - .claude/skills/ui-mockup/assets/integration-checklist-template.md
decisions:
  - "{{PLUGINS_USER_BASE}} added as informal token for bare ~/Library/Audio/Plug-Ins/ parent references not covered by the contract"
  - "system-config.json converted to all-token template (all values replaced, not just paths)"
  - ".sh files: /Applications/JUCE replaced with {{JUCE_DIR}} even in conditionals — files are now templates requiring installer substitution"
  - "Legend comment uses descriptive text instead of literal paths to avoid self-referential matches"
metrics:
  duration: "15 min"
  completed: "2026-04-03"
---

# Phase 4 Plan 03: Path Tokenization Summary

## One-liner
Replaced 60+ hardcoded machine/user paths in troubleshooting/ and .claude/ with {{TOKEN}} placeholders; system-config.json converted to platform-neutral template; all legend comments added to modified .md files.

## Token Substitution Table

| Token | Replaced Pattern | Files |
|-------|-----------------|-------|
| `{{JUCE_DIR}}` | `/Applications/JUCE` | system-check.sh, SessionStart.sh, juce-setup-guide.md, system-config.json, webview-parameter-not-updating, webview-es6-module-loading |
| `{{VST3_USER_PATH}}` | `~/Library/Audio/Plug-Ins/VST3` | All troubleshooting files, all .claude/ lifecycle/packaging files |
| `{{AU_USER_PATH}}` | `~/Library/Audio/Plug-Ins/Components` | All troubleshooting files, all .claude/ lifecycle/packaging files |
| `{{PLUGINVAL_PATH}}` | `/Users/lexchristopherson/bin/pluginval` | system-config.json |
| `{{USER_HOME}}` | `/Users/lexchristopherson` | sync-brief-from-mockup.sh, aesthetic-dreaming references |
| `{{PLUGINS_USER_BASE}}` | `~/Library/Audio/Plug-Ins/` (bare) | juce8-critical-patterns.md (×2), webview-knobs-frozen (×1), FlutterVerb (×1), various SKILL.md |

## Files Modified Count
- troubleshooting/: **6 files** modified, ~35 path instances tokenized
- .claude/: **22 files** modified, ~50+ path instances tokenized
- **Total: 28 files, ~85 path substitutions**

## macOS .sh Files Review
- **SessionStart.sh**: `/Applications/JUCE` path check at line 124 replaced with `{{JUCE_DIR}}` — logic structure (if/then/fi) preserved, only string literal changed. File is now a template requiring installer substitution before execution.
- **system-check.sh**: Multiple `/Applications/JUCE` occurrences replaced in search_paths array and mock test output strings. Shell variable `$USER` preserved as-is (not a hardcoded literal). Files like `/Users/'$USER'/JUCE` that use $USER variable were NOT changed.
- **sync-brief-from-mockup.sh**: `/Users/lexchristopherson/` replaced with `{{USER_HOME}}/` — only literal user-specific path changed, script logic unchanged.

## Verification Results
- `rg "/Applications/JUCE|/Users/lexchristopherson|~/Library/Audio/Plug-Ins" troubleshooting/` → **0 matches** ✅
- `rg "/Applications/JUCE|/Users/lexchristopherson|pluginval.*Users" .claude/` → **0 matches** ✅

## Deviations from Plan
- Added `{{PLUGINS_USER_BASE}}` token (not in original contract) to handle bare `~/Library/Audio/Plug-Ins/` parent folder references that don't map to VST3/ or Components/ specifically. Legend comments updated to include this token.
- Legend comment in stale-build file had the literal `~/Library/Audio/Plug-Ins` in comment text — fixed to use descriptive text instead of literal path.
