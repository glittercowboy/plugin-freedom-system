# macOS Non-Regression Checklist for Phase 4 Changes

<!-- Path tokens: {{JUCE_DIR}}=JUCE root, {{VST3_USER_PATH}}=per-user VST3 (~/Library/Audio/Plug-Ins/VST3), {{AU_USER_PATH}}=per-user AU (~/Library/Audio/Plug-Ins/Components), {{PLUGINVAL_PATH}}=pluginval binary (injected by installer in Phase 5) -->

## Purpose

This checklist verifies that changes made during Phase 4 (Windows stabilization) have **not broken the macOS build or runtime** for GainKnob. Run this after any Phase 4 merge to the main branch.

---

## Prerequisites

Before running this checklist, ensure:

- [ ] macOS 10.13 or later
- [ ] JUCE 8.x installed at `{{JUCE_DIR}}`
- [ ] Xcode with CLI tools: `xcode-select --install`
- [ ] cmake 3.22+: `cmake --version`
- [ ] pluginval for macOS available at `{{PLUGINVAL_PATH}}`

---

## Regression Test Procedure (7 Steps)

### Step 1: Dry-run smoke test
```bash
bash ./scripts/build-and-install.sh GainKnob --dry-run
```
**Expected:** Output shows "DRY RUN" header, resolved paths for VST3 and AU, no errors. Exit code 0.

---

### Step 2: Full build smoke
```bash
cmake --preset macos-default
cmake --build --preset build-gainknob-mac
```
**Expected:** Both commands exit 0. No macOS-specific errors about missing AU frameworks or missing JUCE_AU_DESTINATION.

---

### Step 3: Verify build artifacts
```bash
ls -la build/macos-xcode/plugins/GainKnob/GainKnob_artefacts/Release/VST3/
ls -la build/macos-xcode/plugins/GainKnob/GainKnob_artefacts/Release/AU/
```
**Expected:**
- `GainKnob.vst3` directory present (≥ 1 MB)
- `GainKnob.component` directory present (≥ 1 MB)

---

### Step 4: Install via script
```bash
bash ./scripts/build-and-install.sh GainKnob
```
**Expected:** Script runs through all stages. VST3 and AU installed. Cache cleared. Exit code 0.

---

### Step 5: Verify installed plugins
```bash
ls -la {{VST3_USER_PATH}}/GainKnob.vst3
ls -la {{AU_USER_PATH}}/GainKnob.component
```
**Expected:** Both paths exist, size > 1 MB, timestamps match today's build.

---

### Step 6: Validate VST3 with pluginval
```bash
{{PLUGINVAL_PATH}} --validate {{VST3_USER_PATH}}/GainKnob.vst3 --strictness-level 5
```
**Expected:** `Validation: PASSED` in output. Exit code 0.

---

### Step 7: (Optional) AU validation
```bash
auval -strict -au aufx Gain Manu
```
**Expected:** `AU VALIDATION SUCCEEDED` in output.

---

## Pass Criteria

All commands exit 0. GainKnob loads in Logic Pro or Reaper. Three knobs (GAIN, PAN, FILTER) respond in the WebView UI.

---

## What Changed in Phase 4 and Why It Does NOT Affect macOS

| Change | File | Impact on macOS |
|--------|------|----------------|
| Added `windows-ninja-multi` preset | `CMakePresets.json` | Has `condition: hostSystemName=="Windows"` — never activates on macOS |
| Changed `macos-default` generator from Ninja to Xcode | `CMakePresets.json` | **macOS improvement** — Xcode is required for AU format builds |
| Changed binaryDir for `macos-default` to `build/macos-xcode` | `CMakePresets.json` | Build output path changed; Step 3 above uses the new path |
| Added `windows-vs2022` `CMAKE_CONFIGURATION_TYPES=Release` | `CMakePresets.json` | Windows preset only; macOS condition guard prevents macOS activation |
| Added build presets with `GainKnob_VST3` target | `CMakePresets.json` | macOS build preset `build-gainknob-mac` targets VST3 only; full build still available via `build-and-install.sh` |
| Changed JUCE_VST3_DESTINATION default (WIN32 block only) | `CMakeLists.txt` | Inside `if(WIN32)` — the `else()` macOS block is **unchanged** |
| Added `NEEDS_WEBVIEW2 TRUE` to GainKnob | `plugins/GainKnob/CMakeLists.txt` | JUCE ignores `NEEDS_WEBVIEW2` on non-Windows platforms; no effect |
| Added `#if JUCE_WINDOWS` WebView2 block | `plugins/GainKnob/Source/PluginEditor.cpp` | Preprocessor guard means zero macOS code change; compiles to empty on macOS |
| Added `#if JUCE_WINDOWS` jassert | `plugins/GainKnob/Source/PluginEditor.cpp` | Same guard — zero macOS code change |
| Path tokenization in troubleshooting/ and .claude/ | Various .md/.sh files | Documentation only; no build system change |
| `CMakeUserPresets.json` added to `.gitignore` | `.gitignore` | No build effect on any platform |

**Summary:** Every Phase 4 change that touches build logic is guarded by either `if(WIN32)` (CMake) or `#if JUCE_WINDOWS` (C++) or CMake preset conditions (`hostSystemName=="Windows"`). The macOS code path is strictly additive: the `macos-default` preset was improved (Ninja → Xcode), and the macOS else() branches in CMakeLists.txt were not touched.
