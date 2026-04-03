# Phase 4: estabilizacion - Research

**Researched:** 2026-04-02
**Domain:** Cross-platform JUCE workflow stabilization for Windows and macOS
**Confidence:** HIGH

<user_constraints>
## User Constraints

- No `04-CONTEXT.md` exists for this phase.
- Locked scope from `.planning/ROADMAP.md`: validate the complete Windows workflow with `GainKnob`, fix troubleshooting path issues, and verify macOS still works without regressions after the Windows compatibility changes.
- Preserve the additive/non-destructive macOS approach established in Phases 01-03.

</user_constraints>

<phase_requirements>
## Phase Requirements

| ID | Description | Research Support |
|---|---|---|
| Tarea 4.1 | Probar flujo completo con `GainKnob` en Windows. | Use checked-in CMake presets, explicit WebView2 enablement, official Windows VST3 install paths, and pluginval smoke/functional passes. |
| Tarea 4.2 | Corregir problemas de rutas en el sistema de troubleshooting. | Replace hardcoded OS/user-specific paths with platform-aware tokens and a single canonical path map. |
| Tarea 4.3 | Verificación cruzada en macOS para asegurar no regresiones. | Keep bash/macOS flow as the regression oracle and add a focused smoke pass after Windows fixes land. |

</phase_requirements>

## Summary

Phase 4 should not be planned as "run the current Windows scripts until they happen to pass". The ecosystem now treats three things as part of the normal contract for cross-platform JUCE work: reproducible CMake presets, explicit Windows WebView2 configuration, and official per-user plus per-machine VST3 path handling. `GainKnob` is the correct smoke target because it exercises the Windows build pipeline, VST3 packaging, JUCE Web UI, install logic, and plugin validation in one plugin.

Two hidden issues matter more than the repo currently assumes. First, `plugins/GainKnob/CMakeLists.txt` enables `NEEDS_WEB_BROWSER` but not `NEEDS_WEBVIEW2`, and `plugins/GainKnob/Source/PluginEditor.cpp` creates a `WebBrowserComponent` without explicitly selecting the WebView2 backend or setting a user-data folder. JUCE's current docs say Windows defaults to the IE backend unless WebView2 is explicitly requested, and plugin projects may need a non-default WebView2 user-data folder to avoid access problems. Second, Steinberg now documents a per-user Windows VST3 path with the highest search priority and explicitly notes it is mainly intended for development. The repo's current PowerShell installer defaults to the global `Program Files` VST3 path, which creates avoidable elevation failures during smoke testing.

The troubleshooting system is also still fundamentally macOS-shaped. Repository scan results show many troubleshooting and skill files hardcode `~/Library/Audio/Plug-Ins`, `/Applications/JUCE`, and even user-specific `/Users/...` paths, while the checked-in `.claude/system-config.json` is still a Darwin snapshot. Treat path abstraction as a stabilization task, not a docs cleanup task.

**Primary recommendation:** Add checked-in CMake configure/build/test presets, validate `GainKnob` against the Windows per-user VST3 path first, explicitly enable WebView2 for JUCE web plugins, and convert troubleshooting paths to platform-specific tokens backed by one canonical path map before doing the macOS regression pass.

## Standard Stack

### Core

| Library / Tool | Version | Purpose | Why Standard |
|---|---|---|---|
| JUCE | 8.x | Plugin framework, WebBrowserComponent, CMake integration | JUCE 8 is the current repo baseline and its docs define the Windows WebView2 contract. |
| CMake | 3.22+ | Source-of-truth build system | JUCE's upstream repo requires CMake 3.22+, and the repo already sets `cmake_minimum_required(VERSION 3.22)` at the root. |
| `CMakePresets.json` | Schema v3 | Reproducible configure/build/test entrypoints | CMake and Visual Studio both recommend presets for CLI, IDE, and CI parity. Schema v3 fits the repo's 3.22 baseline. |
| Visual Studio 2022 / MSVC v143 | Current | Primary Windows compiler toolchain | Required by the Windows support scope and already targeted by the repo's PowerShell setup flow. |
| Ninja Multi-Config | CMake 3.17+ | Fast alternate Windows generator with `--config` parity | Multi-config behavior matches Visual Studio more closely than plain Ninja. |
| PowerShell 7.x | Current | Windows automation entrypoint | Already used by the repo and gives predictable native-command/error handling. |
| pluginval | 1.x, prefer latest release | Runtime plugin validation | Official Tracktion validator; current standard for JUCE/VST3 smoke and functional validation. |
| WebView2 Runtime (Evergreen) | Current | Windows web UI runtime | Microsoft's recommended production/runtime mode for WebView2 apps. |

### Supporting

| Tool | Version | Purpose | When to Use |
|---|---|---|---|
| `vswhere.exe` | Current | Visual Studio / MSBuild discovery | Always on Windows. Do not inspect Visual Studio registry keys yourself. |
| `CMakeUserPresets.json` | Local only | User-specific JUCE/tool/path overrides | Use for developer machine overrides and keep it out of git. |
| WebView2 Bootstrapper / Standalone Installer | Current | Runtime installation fallback | Use bootstrapper for online installs; standalone installer for offline machines. |
| Steinberg official VST3 paths | Current platform contract | Install/verification targets | Use per-user Windows VST3 path for dev smoke tests and per-machine path for elevated/release validation. |

### Alternatives Considered

| Instead of | Could Use | Tradeoff |
|---|---|---|
| Checked-in presets | Raw `cmake -S/-B/-G` flags in scripts | Scripts drift across shell, IDE, and CI; presets do not. |
| `Ninja Multi-Config` | Plain `Ninja` | Plain Ninja requires `CMAKE_BUILD_TYPE`; Multi-Config matches VS-style `--config Release`. |
| Evergreen WebView2 Runtime | Fixed Version runtime | Fixed Version is for constrained compatibility environments and adds >250 MB of runtime payload plus permission caveats. |
| Windows per-user VST3 path for smoke tests | Global `Program Files` only | Global path matches release installs, but it adds unnecessary elevation friction for day-to-day Windows validation. |

**Installation stance for this phase**

- Check in `CMakePresets.json`.
- Add `CMakeUserPresets.json` to `.gitignore` if it is introduced.
- Keep the existing PowerShell module as the single Windows tool-discovery layer.
- Keep pluginval as the runtime validator; do not replace it with custom host automation.

## Architecture Patterns

### Recommended Project Structure

```text
plugin-freedom-system/
├── CMakePresets.json             # Checked-in configure/build/test contract
├── CMakeUserPresets.json         # Local overrides only, gitignored
├── scripts/
│   ├── build-and-install.ps1     # Orchestrates Windows flow
│   ├── build-and-install.sh      # macOS regression oracle
│   ├── setup-windows.ps1         # Validates Windows machine state
│   └── lib/windows-automation.psm1
├── troubleshooting/
│   ├── patterns/                 # Platform-neutral guidance + tokens
│   └── ...                       # Entries rendered from canonical paths
└── plugins/GainKnob/
    ├── CMakeLists.txt            # Must opt into WebView2 on Windows
    └── Source/PluginEditor.cpp   # Must explicitly select/configure WebView2
```

### Pattern 1: Preset-Driven Build Matrix

**What:** Define the Windows and macOS configure/build/test contract in `CMakePresets.json`, and reserve `CMakeUserPresets.json` for developer-specific JUCE paths and local overrides.

**When to use:** Immediately for Phase 4. This is the cleanest way to stabilize path handling across CLI, Visual Studio, and future CI.

**Why this is the established pattern now:**

- CMake owns the generator/toolchain contract.
- Visual Studio explicitly recommends `CMakePresets.json`.
- Schema v3 works with the repo's CMake 3.22 baseline and still gives OS conditions plus user-local overrides.

**Example:**

```json
{
  "version": 3,
  "cmakeMinimumRequired": { "major": 3, "minor": 22, "patch": 0 },
  "configurePresets": [
    {
      "name": "windows-vs2022",
      "displayName": "Windows VS2022 Release",
      "generator": "Visual Studio 17 2022",
      "binaryDir": "${sourceDir}/build/windows-vs2022",
      "cacheVariables": {
        "CMAKE_CONFIGURATION_TYPES": "Release",
        "JUCE_PATH": "C:/SDKs/JUCE"
      },
      "condition": {
        "type": "equals",
        "lhs": "${hostSystemName}",
        "rhs": "Windows"
      }
    },
    {
      "name": "windows-ninja-multi",
      "displayName": "Windows Ninja Multi-Config",
      "generator": "Ninja Multi-Config",
      "binaryDir": "${sourceDir}/build/windows-ninja-multi",
      "cacheVariables": {
        "CMAKE_CONFIGURATION_TYPES": "Release",
        "JUCE_PATH": "C:/SDKs/JUCE"
      },
      "condition": {
        "type": "equals",
        "lhs": "${hostSystemName}",
        "rhs": "Windows"
      }
    }
  ],
  "buildPresets": [
    { "name": "build-gainknob-vs", "configurePreset": "windows-vs2022", "configuration": "Release", "targets": ["GainKnob_VST3"] },
    { "name": "build-gainknob-ninja", "configurePreset": "windows-ninja-multi", "configuration": "Release", "targets": ["GainKnob_VST3"] }
  ]
}
```

### Pattern 2: Split Windows Install Paths by Intent

**What:** Use the official Windows per-user VST3 path for development smoke tests, and reserve the global `Program Files` VST3 path for elevated/release validation.

**When to use:** For all Windows Phase 4 validation. Do not make the first smoke test depend on Administrator rights.

**Official path hierarchy that matters:**

- Windows per-user: `%LOCALAPPDATA%\Programs\Common\VST3`
- Windows per-machine: `%ProgramFiles%\Common Files\VST3`
- The Steinberg VST3 Developer Portal says the per-user path has the highest priority and is mainly intended for development.

**Example:**

```powershell
$userVst3   = Join-Path $env:LOCALAPPDATA 'Programs\\Common\\VST3'
$globalVst3 = Join-Path $env:ProgramFiles 'Common Files\\VST3'

$installRoot = if ($Mode -eq 'dev-smoke') { $userVst3 } else { $globalVst3 }

pwsh -File .\scripts\build-plugin.ps1 GainKnob -Vst3InstallDir $installRoot
```

### Pattern 3: Explicit WebView2 Contract for JUCE Plugins

**What:** On Windows, web-based JUCE plugins must opt into WebView2 in both CMake and C++ and should set a non-default user-data folder for plugin-host scenarios.

**When to use:** For every JUCE plugin using `WebBrowserComponent`, including `GainKnob`.

**Why:** JUCE's current docs say Windows defaults to IE unless WebView2 is enabled explicitly, and plugin projects may need `withUserDataFolder(File::tempDirectory)` because the default location can fail inside hosts.

**Example:**

```cmake
juce_add_plugin(GainKnob
    FORMATS VST3 Standalone
    PRODUCT_NAME "GainKnob"
    NEEDS_WEB_BROWSER TRUE
    NEEDS_WEBVIEW2 TRUE
)
```

```cpp
auto options = juce::WebBrowserComponent::Options{}
    .withNativeIntegrationEnabled()
    .withResourceProvider([this](const auto& url) { return getResource(url); });

#if JUCE_WINDOWS
options = options
    .withBackend(juce::WebBrowserComponent::Options::Backend::webview2)
    .withWinWebView2Options(
        juce::WebBrowserComponent::Options::WinWebView2{}
            .withUserDataFolder(
                juce::File::getSpecialLocation(juce::File::tempDirectory)
                    .getChildFile("PluginFreedom-WebView2")));
#endif

if (! juce::WebBrowserComponent::areOptionsSupported(options))
    throw std::runtime_error("Requested WebBrowserComponent options are not supported");
```

### Pattern 4: Canonical Path Map for Troubleshooting Content

**What:** Stop writing troubleshooting docs and skills with literal machine paths. Render them from a small canonical path map keyed by platform and install intent.

**When to use:** Any troubleshooting entry, skill, hook, or command that currently embeds `~/Library/...`, `/Applications/JUCE`, or a user-specific `/Users/...` path.

**Repo-specific reason:** Current repo scan shows many hardcoded macOS paths in `troubleshooting/` and `.claude/`, plus a checked-in Darwin `.claude/system-config.json`.

**Example:**

```markdown
## Install Paths

- Windows (dev VST3): `%LOCALAPPDATA%\\Programs\\Common\\VST3\\${PRODUCT_NAME}.vst3`
- Windows (global VST3): `%ProgramFiles%\\Common Files\\VST3\\${PRODUCT_NAME}.vst3`
- macOS (VST3): `~/Library/Audio/Plug-Ins/VST3/${PRODUCT_NAME}.vst3`
- macOS (AU): `~/Library/Audio/Plug-Ins/Components/${PRODUCT_NAME}.component`
```

### Pattern 5: Keep macOS as the Regression Oracle

**What:** Use the existing bash workflow as the "unchanged behavior" reference while Phase 4 stabilizes Windows.

**When to use:** After each Windows-oriented fix lands.

**Process:**

1. Run Windows smoke on `GainKnob`.
2. Fix the Windows issue.
3. Immediately run the macOS dry-run/build/install smoke using the existing bash script.
4. Only then close the task.

### Anti-Patterns to Avoid

- **Raw generator strings as the only contract:** `cmake -G "Visual Studio 17 2022"` inside scripts is not enough once multiple OS/toolchain/path combinations exist.
- **Program Files as the first Windows smoke target:** it converts permission issues into false build-system failures.
- **Default `WebBrowserComponent` backend on Windows:** current JUCE docs still describe IE as the default backend.
- **Patching troubleshooting files one by one with literal paths:** it guarantees drift and keeps macOS assumptions alive.
- **Trusting checked-in `.claude/system-config.json` across machines:** current file is a macOS snapshot, not a portable source of truth.

## Don't Hand-Roll

| Problem | Don't Build | Use Instead | Why |
|---|---|---|---|
| Build matrix / generator selection | Custom shell logic as the only source of truth | `CMakePresets.json` + `CMakeUserPresets.json` | CMake and Visual Studio both support this natively across CLI, IDE, and CI. |
| Visual Studio/MSBuild discovery | Registry scraping or path guessing | `vswhere.exe` | Microsoft's supported discovery tool. |
| Windows VST3 install rules | Your own path conventions | Steinberg's documented per-user and per-machine VST3 paths | Host scan order and expected locations are already defined. |
| Web UI runtime validation | Custom browser-host probes before basic smoke | JUCE `areOptionsSupported` + WebView2 runtime detection + pluginval | Official stack already exposes the runtime contract. |
| Plugin validation harness | Custom DAW launchers as first-line validation | pluginval CLI; later, pluginval's CMake/CTest integration | Existing tool already covers smoke and strict validation. |

**Key insight:** The hard part in this phase is not compilation. It is aligning the repo with the platform contracts already defined by CMake, JUCE, Microsoft, Steinberg, and pluginval so path failures stop masquerading as architecture failures.

## Common Pitfalls

### Pitfall 1: `NEEDS_WEBVIEW2` is missing, so Windows silently uses the wrong backend

**What goes wrong:** The plugin builds, but the Windows UI behaves like an old IE host or fails unexpectedly.

**Why it happens:** JUCE documents IE as the default Windows backend unless WebView2 is explicitly enabled.

**How to avoid:** Add `NEEDS_WEBVIEW2 TRUE` in CMake and request `Backend::webview2` in `PluginEditor.cpp`.

**Warning signs:** Blank page, missing JS features, different behavior from the same UI on macOS.

### Pitfall 2: WebView2 user-data folder access fails inside a plugin host

**What goes wrong:** WebView2 initializes inconsistently or breaks only inside the DAW host.

**Why it happens:** JUCE warns that plugin projects may need a non-default user-data folder because host permissions can block the default location.

**How to avoid:** Set `withUserDataFolder(File::getSpecialLocation(File::tempDirectory).getChildFile(...))` on Windows.

**Warning signs:** Standalone works, DAW host fails; failures differ by DAW or user account.

### Pitfall 3: Windows smoke testing only targets `Program Files`

**What goes wrong:** The workflow "fails on Windows" when the real issue is missing elevation.

**Why it happens:** The repo currently defaults to `C:\Program Files\Common Files\VST3`, but Steinberg documents a per-user development path with higher scan priority.

**How to avoid:** Use `%LOCALAPPDATA%\Programs\Common\VST3` for dev smoke and reserve global path validation for elevated or packaging checks.

**Warning signs:** Build succeeds, install fails; DAW does not see the plug-in unless PowerShell is elevated.

### Pitfall 4: Preset schema is newer than the repo's minimum CMake

**What goes wrong:** A new preset file is added, but older supported CMake versions refuse to parse it.

**Why it happens:** Workflow presets require preset schema v6, which requires CMake 3.25, while the repo currently targets CMake 3.22.

**How to avoid:** Use preset schema v3 for Phase 4 unless the repo intentionally raises its minimum CMake version.

**Warning signs:** `cmake --preset ...` fails before configure, even though `cmake -S -B` works.

### Pitfall 5: Troubleshooting content is still macOS-only after the Windows fixes

**What goes wrong:** Build/install succeeds on Windows, but troubleshooting advice still sends users to `~/Library/...` or `/Applications/JUCE`.

**Why it happens:** The repo still contains many hardcoded macOS paths and a checked-in Darwin `.claude/system-config.json`.

**How to avoid:** Centralize the path map and render platform-specific docs/skills from it.

**Warning signs:** Search hits for `/Applications/JUCE`, `/Users/`, or `~/Library/Audio/Plug-Ins` in Windows-facing docs and skills.

### Pitfall 6: pluginval GUI checks are used as the first Windows smoke test

**What goes wrong:** Validation hangs or fails in non-interactive Windows sessions even though the plug-in binary is otherwise fine.

**Why it happens:** GUI/browser-backed validation is more fragile than headless smoke on Windows sessions and CI-like environments.

**How to avoid:** Start with `--skip-gui-tests`, then do GUI/manual validation once install/runtime basics are confirmed.

**Warning signs:** Stage 1/2 validation is flaky, but manual DAW launch works.

### Pitfall 7: AU expectations leak into Windows acceptance criteria

**What goes wrong:** Windows verification fails because `.component` output is missing.

**Why it happens:** AU is an Apple format, and the repo already guards AU out on Windows in plugin CMake.

**How to avoid:** Windows acceptance criteria validate VST3 only. macOS regression validates VST3 and AU.

**Warning signs:** Windows tasks mention AU artifacts, AU install folders, or AU cache clearing.

## Code Examples

Verified patterns from official sources and current repo constraints:

### 1. Detect WebView2 Runtime Before Running Windows Web UI Validation

```powershell
$webView2Keys = @(
    'HKLM:\SOFTWARE\WOW6432Node\Microsoft\EdgeUpdate\Clients\{F3017226-FE2A-4295-8BDF-00C3A9A7E4C5}',
    'HKCU:\Software\Microsoft\EdgeUpdate\Clients\{F3017226-FE2A-4295-8BDF-00C3A9A7E4C5}'
)

$webView2Version = $webView2Keys |
    ForEach-Object { (Get-ItemProperty -Path $_ -Name pv -ErrorAction SilentlyContinue).pv } |
    Where-Object { $_ -and $_ -ne '0.0.0.0' } |
    Select-Object -First 1

if (-not $webView2Version) {
    Write-Warning 'WebView2 Runtime is missing. Install the Evergreen runtime before Windows UI validation.'
}
```

Source: Microsoft WebView2 distribution docs

### 2. Build `GainKnob` from Presets Instead of Reconstructing Generator Flags

```powershell
cmake --preset windows-vs2022
cmake --build --preset build-gainknob-vs
```

Source: CMake presets docs + Visual Studio CMake docs

### 3. Windows Smoke Install Goes to the Per-User VST3 Folder First

```powershell
$devVst3 = Join-Path $env:LOCALAPPDATA 'Programs\Common\VST3'
pwsh -File .\scripts\build-plugin.ps1 GainKnob -Vst3InstallDir $devVst3
```

Source: Steinberg VST3 Developer Portal + current repo `build-and-install.ps1`

### 4. WebView2-First JUCE Editor Construction

```cpp
auto options = juce::WebBrowserComponent::Options{}
    .withNativeIntegrationEnabled()
    .withResourceProvider([this](const auto& url) { return getResource(url); });

#if JUCE_WINDOWS
options = options
    .withBackend(juce::WebBrowserComponent::Options::Backend::webview2)
    .withWinWebView2Options(
        juce::WebBrowserComponent::Options::WinWebView2{}
            .withUserDataFolder(
                juce::File::getSpecialLocation(juce::File::tempDirectory)
                    .getChildFile("PluginFreedom-WebView2")));
#endif

webView = std::make_unique<juce::WebBrowserComponent>(options);
webView->goToURL(juce::WebBrowserComponent::getResourceProviderRoot());
```

Source: JUCE `WebBrowserComponent` and `WinWebView2` docs

### 5. Troubleshooting Docs Must Express Platform Paths Explicitly

```markdown
## Verify Installed Binary

- Windows dev VST3:
  `%LOCALAPPDATA%\Programs\Common\VST3\GainKnob.vst3`
- Windows global VST3:
  `%ProgramFiles%\Common Files\VST3\GainKnob.vst3`
- macOS VST3:
  `~/Library/Audio/Plug-Ins/VST3/GainKnob.vst3`
- macOS AU:
  `~/Library/Audio/Plug-Ins/Components/GainKnob.component`
```

Source: Steinberg VST3 docs + Apple AU docs

## State of the Art

| Old Approach | Current Approach | When Changed | Impact |
|---|---|---|---|
| Ad-hoc generator flags in scripts | `CMakePresets.json` + `CMakeUserPresets.json` | CMake presets are now the recommended shared config path in CMake and Visual Studio docs | One source of truth for CLI, IDE, and CI builds |
| Plain `Ninja` for non-VS builds | `Ninja Multi-Config` when you want VS-style `--config` flows | Added in CMake 3.17 | Better parity with Visual Studio and fewer config-specific script branches |
| Implicit/default Windows web backend | Explicit WebView2 enablement in CMake and C++ | Current JUCE docs require explicit WebView2 opt-in | Removes IE fallback ambiguity |
| Program Files-only Windows VST3 testing | User-level VST3 path first for development | Current Steinberg VST3 docs prioritize the per-user path | Eliminates unnecessary elevation as a blocker |
| Custom validation loops only | pluginval plus optional CTest integration | pluginval 1.0.4 release notes added a CMake module for CTest registration | Better future CI path without inventing a new validator |
| Jump straight to workflow presets | Stay on preset schema v3/v4 until min CMake is raised | Workflow presets need preset schema v6 / CMake 3.25 | Avoids introducing a preset file the repo's supported CMake cannot parse |

**Deprecated/outdated for this repo**

- Treating `.claude/system-config.json` as a portable checked-in truth source.
- Treating `C:\Program Files\Common Files\VST3` as the only meaningful Windows validation target.
- Assuming `NEEDS_WEB_BROWSER TRUE` is enough for a modern Windows JUCE web plugin.

## Open Questions

1. **Should the default Windows install target stay global or become dev-first?**
   - What we know: Earlier requirements targeted the global VST3 folder, but Steinberg now documents the user path as highest-priority and mainly for development.
   - What's unclear: Whether the project wants release-style defaults or development-style defaults for day-to-day `/install-plugin` behavior.
   - Recommendation: Keep global install as a packaging/release mode, but add a dev-smoke mode or preset that defaults to the per-user path.

2. **How many plugins need the WebView2 fix, not just `GainKnob`?**
   - What we know: Several plugins in the repo use `WebBrowserComponent`.
   - What's unclear: Which plugin targets already satisfy the full Windows WebView2 contract.
   - Recommendation: Audit every plugin with `goToURL(getResourceProviderRoot())` and `NEEDS_WEB_BROWSER TRUE` before closing the phase.

3. **How should troubleshooting content be templated?**
   - What we know: The current repo contains many literal macOS paths and user-specific paths.
   - What's unclear: Whether the team wants token substitution, platform blocks, or generator-backed docs.
   - Recommendation: Pick the smallest abstraction that centralizes paths once and can be consumed by both scripts and troubleshooting docs.

## Validation Architecture

### Test Framework

| Property | Value |
|---|---|
| Framework | Scripted smoke checks + pluginval + manual DAW confirmation |
| Config file | `CMakePresets.json` |
| Quick run command | `pwsh -File .\scripts\build-plugin.ps1 GainKnob --dry-run` |
| Full Windows smoke | `pwsh -File .\scripts\build-plugin.ps1 GainKnob -Vst3InstallDir "$env:LOCALAPPDATA\Programs\Common\VST3"` |
| macOS regression smoke | `bash ./scripts/build-and-install.sh GainKnob --dry-run` |

### Phase Requirements → Test Map

| Req ID | Behavior | Test Type | Automated Command | File Exists? |
|---|---|---|---|---|
| Tarea 4.1 | Windows `GainKnob` configure/build/install path works | smoke/integration | `cmake --preset windows-vs2022` + `cmake --build --preset build-gainknob-vs` + `pwsh -File .\scripts\build-plugin.ps1 GainKnob -Vst3InstallDir "$env:LOCALAPPDATA\Programs\Common\VST3"` | ❌ Wave 0 |
| Tarea 4.1 | Windows runtime validation works | smoke/functional | `pluginval.exe --validate "<installed GainKnob.vst3>" --skip-gui-tests --strictness-level 10 --timeout-ms 180000` | ✅ existing tool path logic |
| Tarea 4.2 | Troubleshooting content has no hardcoded macOS-only paths in Windows-facing flows | static audit | `rg -n "/Applications/JUCE|~/Library/Audio/Plug-Ins|/Users/" .\troubleshooting .\.claude` | ✅ |
| Tarea 4.3 | macOS workflow still builds/installs from bash flow | smoke/manual external | `bash ./scripts/build-and-install.sh GainKnob --dry-run` and then real build on a macOS machine | ✅ existing script |

### Sampling Rate

- **Per Windows task:** preset configure/build + `GainKnob` smoke install to per-user VST3 path
- **Per Windows UI-affecting task:** pluginval smoke with `--skip-gui-tests`
- **Per phase wave merge:** one manual DAW launch on Windows
- **Phase gate:** macOS dry-run/build smoke after the last Windows fix

### Wave 0 Gaps

- [ ] `CMakePresets.json` does not exist yet.
- [ ] Windows acceptance criteria do not yet separate dev-smoke install path from global/release install path.
- [ ] `GainKnob` does not currently opt into `NEEDS_WEBVIEW2` in CMake.
- [ ] `GainKnob` does not currently request `Backend::webview2` or a Windows WebView2 user-data folder in `PluginEditor.cpp`.
- [ ] Troubleshooting content still contains many literal macOS paths and user-specific paths.

## Sources

### Primary (HIGH confidence)

- CMake presets manual: https://cmake.org/cmake/help/latest/manual/cmake-presets.7.html
- CMake `Ninja Multi-Config` generator docs: https://cmake.org/cmake/help/latest/generator/Ninja%20Multi-Config.html
- Visual Studio CMake docs: https://learn.microsoft.com/en-us/cpp/build/cmake-projects-in-visual-studio?view=msvc-170
- JUCE `WebBrowserComponent` docs: https://docs.juce.com/develop/classWebBrowserComponent.html
- JUCE `WebBrowserComponent::Options` docs: https://docs.juce.com/master/classWebBrowserComponent_1_1Options.html
- JUCE `WinWebView2` docs: https://docs.juce.com/master/classjuce_1_1WebBrowserComponent_1_1Options_1_1WinWebView2.html
- Microsoft WebView2 distribution docs: https://learn.microsoft.com/en-us/microsoft-edge/webview2/concepts/distribution
- Steinberg VST3 Developer Portal, locations: https://steinbergmedia.github.io/vst3_dev_portal/pages/Technical+Documentation/Locations+Format/Plugin+Locations.html
- Apple Audio Unit docs: https://developer.apple.com/library/archive/documentation/General/Conceptual/ExtensibilityPG/AudioUnit.html
- Tracktion pluginval repo: https://github.com/Tracktion/pluginval
- Tracktion pluginval releases: https://github.com/Tracktion/pluginval/releases
- Local repo evidence:
  - `CMakeLists.txt`
  - `scripts/build-and-install.ps1`
  - `scripts/lib/windows-automation.psm1`
  - `plugins/GainKnob/CMakeLists.txt`
  - `plugins/GainKnob/Source/PluginEditor.cpp`
  - `.claude/system-config.json`

### Secondary (MEDIUM confidence)

- Steinberg Help Center VST path articles, used to corroborate install locations and scan behavior with the developer portal docs.
- pluginval 1.0.4 release notes, used for the CTest/CMake integration observation because the repo does not yet expose usage docs for that module.

### Tertiary (LOW confidence)

- None.

## Metadata

**Confidence breakdown:**

- Standard stack: HIGH - backed by official CMake, JUCE, Microsoft, Steinberg, and pluginval sources.
- Architecture patterns: HIGH - official platform contracts mapped directly onto the current repo layout.
- Common pitfalls: HIGH - critical pitfalls are confirmed by official docs and repository scans; only pluginval CTest usage detail is MEDIUM.

**Research date:** 2026-04-02
**Valid until:** 2026-05-02
