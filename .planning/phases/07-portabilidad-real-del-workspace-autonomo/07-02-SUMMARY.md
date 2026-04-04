---
phase: 07-portabilidad-real-del-workspace-autonomo
plan: "02"
subsystem: installer-autonomy-contract
tags:
  - autonomy
  - workspace
  - cmake
  - manifest
  - installer
dependency_graph:
  requires:
    - 07-01
  provides:
    - explicit-plugins-manifest-contract
    - isolated-workspace-build-entrypoint
    - autonomy-verification-path
  affects:
    - scripts/install.ps1
    - PLUGINS.md
    - scripts/verify-multi-agent-sharing.ps1
tech_stack:
  added:
    - workspace-build/CMakeLists.txt (generated per plugin — standalone JUCE wrapper)
    - workspace-build/CMakePresets.json (generated per plugin — windows-standalone + macos-standalone presets)
  patterns:
    - Explicit workspace manifest generation (not hardlink semantics)
    - Idempotent root registry update via installer
    - Isolated workspace build via wrapper project in workspace-build/
    - Verification script check expansion (Checks 4 + 5)
key_files:
  modified:
    - scripts/install.ps1
    - PLUGINS.md
    - scripts/verify-multi-agent-sharing.ps1
decisions:
  - "Workspace-local PLUGINS.md is generated (not hardlinked) to allow explicit sync and rename tracking"
  - "Isolated build uses workspace-build/ subdirectory with self-contained CMakeLists.txt + CMakePresets.json"
  - "Update-RootPluginsRegistry is idempotent: checks plugin name before adding new row"
  - "Verification Checks 4+5 are soft-warn for pre-contract plugins (yellow) not hard failures"
metrics:
  completed_date: "2026-04-03"
  tasks_completed: 3
  files_modified: 3
---

# Phase 7 Plan 02: Autonomy Contract for Scaffolded Plugin Workspaces Summary

**One-liner:** Replaced implicit PLUGINS.md hardlink with an explicit generated manifest + root registry update, added isolated workspace build entrypoints (`workspace-build/`), and extended verification to cover both autonomy artifacts.

## What Was Built

### Task 1 — Explicit PLUGINS.md Manifest Contract

**Problem:** The installer injected `PLUGINS.md` into each plugin workspace via a Windows hardlink. Hardlinks cannot track folder rename semantics, have no documented sync path, and silently diverge when the root registry changes. The manifest model was entirely opaque.

**Solution implemented in `scripts/install.ps1`:**

1. **Removed `PLUGINS.md` from `Get-WorkspaceInjectionSpecs`** — it is no longer hardlinked into the plugin workspace.

2. **Added `Get-WorkspacePluginsManifestContent`** — generates a workspace-local `PLUGINS.md` with:
   - An autonomy contract block (HTML comment) documenting root vs workspace roles
   - Plugin entry with creation date, source platform (`windows`/`macos`), and type
   - Relative plugin path (`./plugins/<PluginName>`)
   - Explicit sync and rename instructions

3. **Added `Sync-WorkspaceManifest`** — callable helper that regenerates the workspace manifest from current metadata. This is the documented explicit refresh path for rename/move scenarios.

4. **Added `Update-RootPluginsRegistry`** — idempotent function that adds the new plugin row to the root `PLUGINS.md`. Inserts before the `**For detailed plugin**` annotation line. Skips if plugin name already present.

5. **Updated `Test-PluginScaffold`** — now requires `PLUGINS.md` and `workspace-build\CMakeLists.txt` as scaffold correctness artifacts alongside the source files.

6. **Updated `New-PluginScaffold`** — calls `Sync-WorkspaceManifest`, `New-IsolatedWorkspaceBuildEntrypoint`, and `Update-RootPluginsRegistry` after the existing scaffold steps.

**`PLUGINS.md` (root registry) changes:**
- Updated "Build Management" section with Windows-first paths (`%LOCALAPPDATA%\Programs\Common\VST3\`)
- Added "Workspace Manifest Model" section documenting the sync semantics, refresh procedure, and isolated workspace builds

### Task 2 — Isolated Workspace Build Entrypoint

**Problem:** A plugin workspace staged outside the repository root had no standalone configure path — it depended on the root `CMakeLists.txt` for JUCE discovery and the `project()` call.

**Solution implemented in `scripts/install.ps1`:**

1. **`Get-StandaloneWorkspaceCMakeTemplate`** — generates `workspace-build/CMakeLists.txt` with:
   - Own `project(<PluginName>StandaloneWorkspace)` declaration
   - Platform-default JUCE path detection (mirrors root CMakeLists.txt)
   - `add_subdirectory(${JUCE_PATH} JUCE)` for JUCE discovery
   - `add_subdirectory(.. <TargetName>)` to include the plugin from the parent directory

2. **`Get-WorkspaceBuildPresetsTemplate`** — generates `workspace-build/CMakePresets.json` with:
   - `windows-standalone` preset (VS2022, x64, `${hostSystemName}` condition guard)
   - `macos-standalone` preset (Xcode, Darwin condition guard)
   - Preset names intentionally distinct from root presets to avoid collisions

3. **`New-IsolatedWorkspaceBuildEntrypoint`** — creates `workspace-build/` and writes both files.

**Root build topology unchanged:** `CMakeLists.txt` retains `project(JUCEPlugins` and the glob auto-discovery. `CMakePresets.json` retains existing `windows-vs2022`, `windows-ninja-multi`, and `macos-default` presets.

**Isolated build usage (staged temp directory):**
```powershell
# After staging plugins/<PluginName>/ to a temp location:
cd workspace-build
cmake --preset windows-standalone   # Windows Visual Studio 2022
cmake --build build/windows --config Release
```

### Task 3 — Verification Script Extensions

**Extended `scripts/verify-multi-agent-sharing.ps1` with two new checks:**

**CHECK 4 — Autonomous workspace artifacts:**
- Iterates all scaffolded plugins (those with `CMakeLists.txt`)
- For each, checks:
  - `PLUGINS.md` present with `Plugin Registry` section
  - `workspace-build/CMakeLists.txt` with JUCE `add_subdirectory` + `project()` calls
  - `workspace-build/CMakePresets.json` with expected preset names
- Pre-contract plugins (no `workspace-build/`) get yellow warnings (not failures)

**CHECK 5 — Workspace manifest sync correctness:**
- Verifies root `PLUGINS.md` has `Plugin Registry` section
- Checks (soft, yellow) that root `PLUGINS.md` documents the Workspace Manifest Model

## Decisions Made

1. **Generated manifest over hardlink** — Hardlinks are opaque to rename tracking. A generated workspace PLUGINS.md carries the autonomy contract inline and has a well-defined refresh path (`Sync-WorkspaceManifest`).

2. **workspace-build/ as isolated entrypoint** — A subdirectory wrapper is the minimum viable architecture: the plugin's own `CMakeLists.txt` stays unchanged (used by root discovery), while `workspace-build/CMakeLists.txt` wraps it with the JUCE setup needed for standalone use.

3. **Preset name differentiation** — `windows-standalone` / `macos-standalone` avoid collisions with root presets when both CMakePresets.json files are in scope simultaneously.

4. **Idempotent root registry update** — `Update-RootPluginsRegistry` checks the existing content before inserting, so repeated installer runs on the same plugin don't duplicate entries.

5. **Soft-warn for pre-contract plugins** — Check 4 uses yellow (not red) for plugins that predate the autonomy contract (e.g., `GainKnob`, `DriveVerb`). This avoids failing the verification run for the entire existing plugin set.

## Deviations from Plan

None — plan executed exactly as specified.

## Verification Results

**Task 1 automated check:**
- `install.ps1` matches `PLUGINS\.md` ✓ (multiple references: `Get-WorkspaceInjectionSpecs` comment, manifest functions, registry update functions)
- `PLUGINS.md` matches `Plugin Registry` ✓ (line 58: `## Plugin Registry`)

**Task 2 automated check:**
- `CMakeLists.txt` matches `project\(JUCEPlugins` ✓ (root topology unchanged)
- `CMakePresets.json` matches `windows` ✓ (existing presets preserved)
- `install.ps1` matches `CMake` and `preset` ✓ (standalone template functions + preset template)

**Task 3 automated check:**
- `verify-multi-agent-sharing.ps1` matches `ReparsePoint` ✓ (Check 1 baseline preserved)
- `verify-multi-agent-sharing.ps1` matches `skills` ✓ (Check 1 + Check 3 skill compliance)

## Self-Check

### Files modified
- `scripts/install.ps1` — MODIFIED (manifest contract + isolated build + registry update functions) ✓
- `PLUGINS.md` — MODIFIED (workspace manifest model doc + Windows-first build management) ✓
- `scripts/verify-multi-agent-sharing.ps1` — MODIFIED (Checks 4+5 added) ✓

### Key function presence
- `Get-WorkspacePluginsManifestContent` in install.ps1 ✓
- `Sync-WorkspaceManifest` in install.ps1 ✓
- `Update-RootPluginsRegistry` in install.ps1 ✓
- `Get-StandaloneWorkspaceCMakeTemplate` in install.ps1 ✓
- `Get-WorkspaceBuildPresetsTemplate` in install.ps1 ✓
- `New-IsolatedWorkspaceBuildEntrypoint` in install.ps1 ✓
- `Test-PluginScaffold` updated to check `PLUGINS.md` + `workspace-build\CMakeLists.txt` ✓
- `New-PluginScaffold` updated to call new autonomy functions ✓
- CHECK 4 + CHECK 5 in verify-multi-agent-sharing.ps1 ✓

## Self-Check: PASSED
