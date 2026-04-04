# Phase 05: crear instalador - Research

**Researched:** 2026-04-03
**Domain:** Cross-platform PowerShell bootstrapper for JUCE project scaffolding
**Confidence:** MEDIUM

<user_constraints>
## User Constraints (from CONTEXT.md)

### Locked Decisions

### Plataformas e invocación
- Un único script PowerShell (`scripts/install.ps1`) que detecta el OS en runtime y bifurca la lógica necesaria
- Cubre Windows y macOS desde el primer release
- El usuario lo ejecuta al clonar el repo; no hay descarga separada

### Wizard interactivo
- El script conduce al usuario con preguntas: nombre del plugin, empresa, tipo (instrumento/efecto)
- No requiere flags ni archivo de config previo

### Skeleton del plugin
- Genera: `PluginProcessor.cpp`, `PluginProcessor.h`, `PluginEditor.cpp`, `PluginEditor.h`, `CMakeLists.txt`
- El `CMakeLists.txt` generado ya tiene el patrón cross-platform (WIN32 guard para AU) aplicado
- El plugin se crea dentro del repo en `plugins/<NombrePlugin>/`
- Se registra en el `CMakeLists.txt` raíz automáticamente

### Setup de JUCE
- Detecta si JUCE ya está instalado en la ruta default (`C:/SDKs/JUCE` en Windows, `/Applications/JUCE` en macOS)
- Si ya existe: lo usa sin tocar
- Si no existe: lo descarga/instala en la ruta default

### Setup multi-agente
- Ejecuta `setup-sharing.ps1` automáticamente como parte de la corrida
- Incluye: junctions NTFS para Codex, actualización de `skill_directories` en Copilot config, Gemini probe

### Post-instalación
- Ejecuta `cmake --preset` (o equivalente) al terminar para validar que el nuevo plugin configura correctamente
- No inicializa ni toca git

### Permisos
- Pide elevación admin/sudo solo cuando es necesario (ej. instalar JUCE en ruta de sistema)
- Notifica al usuario antes de pedir elevación

### Manejo de errores
- Si una dependencia falla: pregunta al usuario si quiere continuar o abortar (no falla silenciosamente ni continúa solo)

### Idempotencia
- Si el script se corre de nuevo, detecta qué ya está hecho y saltea esos pasos sin romper el estado existente

### Output
- Colores y checkmarks por paso, consistente con el estilo de `setup-windows.ps1` existente

### Documentación
- Sección "Quick Start" en `README.md` con el comando exacto a correr

### Claude's Discretion
- Estructura interna del script (funciones, helpers, orden de pasos)
- Mecanismo exacto de descarga de JUCE (git clone, zip download, etc.)
- Formato exacto de las preguntas del wizard
- Manejo de versiones de JUCE (siempre última, o fija)

### Deferred Ideas (OUT OF SCOPE)
- Ninguna — la discusión se mantuvo dentro del scope de la fase.
</user_constraints>

## Summary

La arquitectura correcta para esta fase no es “un script gigante que corre comandos”. Es un orquestador PowerShell 7 con pasos idempotentes y comprobables: preflight, provisioning de dependencias, setup multi-agente, scaffold por templates, y validación CMake final. El repo ya tiene piezas reutilizables que deben fijar la dirección: `scripts/lib/windows-automation.psm1` para detección/elevación en Windows, `scripts/setup-sharing.ps1` para el setup multi-agente, `plugins/TEMPLATE-HEADLESS-EDITOR` como precedente de template, y un `CMakeLists.txt` raíz que ya auto-descubre `plugins/*/CMakeLists.txt`.

Los dos “unknown unknowns” más importantes son: 1) macOS no puede ejecutar `install.ps1` en una máquina fresca si `pwsh` no existe todavía, así que “un solo script PowerShell sin prerequisitos” entra en conflicto con la realidad de plataforma; 2) el `scripts/setup-sharing.ps1` actual es Windows-oriented (junctions NTFS, `USERPROFILE`, `.copilot\\config.json`) y no puede invocarse ciegamente en macOS. El plan debe tratar ambos como restricciones de implementación reales, no como detalles menores.

**Primary recommendation:** Use `pwsh` 7 as the single orchestrator, keep the repo on the current `JUCE_PATH + add_subdirectory` architecture, add repo-shared CMake presets for validation, scaffold from checked-in templates, and treat macOS bootstrap + macOS-safe multi-agent setup as explicit subproblems instead of assuming the current Windows scripts already cover them.

## Standard Stack

### Core

| Tool / Component | Version | Purpose | Why Standard |
|---|---|---|---|
| PowerShell Core (`pwsh`) | 7.5.x stable or 7.6 LTS | Single cross-platform runtime for `install.ps1` | PowerShell Desktop is Windows-only; Microsoft’s macOS docs are for PowerShell 7, and `$IsWindows` / `$IsMacOS` are built-in only in modern Core workflows. |
| `CMakePresets.json` | Schema v3 | Shared configure/build entrypoints | CMake presets are the standard way to share build settings; schema v3 preserves host conditions without raising the floor above JUCE’s documented CMake 3.22 minimum. |
| JUCE source checkout at default path | Pin to `8.0.12` by default | Framework source consumed by root `add_subdirectory(${JUCE_PATH} JUCE)` | This matches the repo’s current architecture and avoids a destructive switch to `find_package` in this phase. |
| CMake | `>= 3.22` | Configure the repo and generated plugin | JUCE’s current CMake API requires 3.22 or newer. |
| Git | Current stable via package manager | Clone/pin JUCE and support repo workflows | Needed anyway by the phase, and the safest JUCE provisioning path is a pinned shallow clone. |
| Native build toolchain | Windows: VS 2022 Native Desktop workload; macOS: Xcode CLT / Xcode | Make `cmake` configure meaningfully validate the host | JUCE explicitly requires a build toolchain in addition to CMake. |

### Supporting

| Component | Version | Purpose | When to Use |
|---|---|---|---|
| `winget` | Current client | Install Git, CMake, and VS workload on Windows | Use for Windows dependency installation; prefer exact IDs with `--id -e --source winget`. |
| Homebrew | Current supported install | Install Git and CMake on macOS | Use when `brew` exists or after installing Homebrew; note that Homebrew itself requires Xcode CLT/Xcode. |
| `vswhere.exe` | Bundled with VS installer | Detect Visual Studio / MSBuild precisely | Use instead of registry scraping or PATH guessing. |
| `scripts/lib/windows-automation.psm1` | Existing repo helper | Reuse Windows detection, log, elevation helpers | Do not duplicate Windows-specific helper logic in `install.ps1`. |
| `plugins/TEMPLATE-HEADLESS-EDITOR` | Existing repo template | Minimal editor template | Use as the default low-dependency editor pattern for scaffolding. |

### Alternatives Considered

| Instead of | Could Use | Tradeoff |
|---|---|---|
| `JUCE_PATH` + `add_subdirectory(${JUCE_PATH} JUCE)` | `find_package(JUCE CONFIG REQUIRED)` | Officially supported, but changing the repo to CMake-installed JUCE is a larger architectural migration and violates the phase’s “don’t break existing macOS logic” constraint. |
| Pinned `git clone --branch <tag> --depth 1` for JUCE | Download release zip/tarball | Archive download works, but Git is already a required dependency and clone-by-tag is easier to inspect, update, and re-run idempotently. |
| Minimal editor / headless editor scaffold | WebView-based editor scaffold | WebView immediately expands Windows dependency surface (`NEEDS_WEBVIEW2`, frontend assets, resource provider wiring) and is the wrong default for a bootstrap validator. |
| Preset-driven validation | Hand-built `cmake -S ... -B ... -G ...` strings only | Manual command assembly works, but presets are the current standard for shared developer/CI config and reduce OS branching. |

**Installation:**
```powershell
# Windows
winget install --id Git.Git -e --source winget --accept-package-agreements --accept-source-agreements
winget install --id Kitware.CMake -e --source winget --accept-package-agreements --accept-source-agreements
winget install --id Microsoft.VisualStudio.Community --source winget --override "--add Microsoft.VisualStudio.Workload.NativeDesktop --includeRecommended --passive --wait"

# macOS
brew install git
brew install cmake
# If pwsh is missing, install PowerShell 7 first using Microsoft's supported package or tarball flow.
```

## Architecture Patterns

### Recommended Project Structure

```text
scripts/
├── install.ps1                     # New orchestrator
├── setup-sharing.ps1               # Reused, but must be gated/refactored for macOS
├── lib/
│   ├── windows-automation.psm1     # Existing Windows helpers
│   ├── install-common.psm1         # New cross-platform helpers
│   └── plugin-template.psm1        # New template/token replacement helpers
└── templates/
    └── plugin-basic/
        ├── CMakeLists.txt
        └── Source/
            ├── PluginProcessor.h
            ├── PluginProcessor.cpp
            ├── PluginEditor.h
            └── PluginEditor.cpp

CMakePresets.json                   # Repo-shared configure presets
plugins/
└── <PluginName>/
    ├── CMakeLists.txt
    └── Source/
```

### Pattern 1: Probe-First Idempotent Pipeline
**What:** Each step asks “is the desired state already true?” before doing work. No persisted installer state is needed; the filesystem and toolchain are the source of truth.
**When to use:** For dependency checks, JUCE provisioning, plugin directory creation, multi-agent setup, and final CMake validation.
**Example:**
```powershell
# Source: repo patterns + PowerShell automatic variables docs
function Invoke-Step {
    param(
        [string]$Name,
        [scriptblock]$Probe,
        [scriptblock]$Apply
    )

    if (& $Probe) {
        Write-Host "✓ $Name already satisfied" -ForegroundColor Green
        return $true
    }

    & $Apply
    return [bool](& $Probe)
}
```

### Pattern 2: OS Adapters Behind Stable Step Names
**What:** `Ensure-Git`, `Ensure-CMake`, `Ensure-Juce`, `Ensure-BuildToolchain`, `Invoke-SetupSharing`, `New-PluginScaffold`, `Invoke-CMakeValidation` stay stable; only the internals branch by OS.
**When to use:** Always. Do not make the main flow a long `if ($IsWindows) { ... } elseif ($IsMacOS) { ... }` blob.
**Example:**
```powershell
# Source: Microsoft Learn about_automatic_variables
function Get-HostPlatform {
    if ($IsWindows) { return 'windows' }
    if ($IsMacOS)   { return 'macos' }
    throw 'Unsupported OS. Phase 5 supports Windows and macOS only.'
}
```

### Pattern 3: Template-Based Scaffold, Not Source Synthesis
**What:** Keep checked-in template files and replace a small token set (`[PluginName]`, company name, format list, plugin code).
**When to use:** For `PluginProcessor.*`, `PluginEditor.*`, and plugin-local `CMakeLists.txt`.
**Example:**
```powershell
# Source: repo template precedent in plugins/TEMPLATE-HEADLESS-EDITOR
function Expand-TemplateFile {
    param(
        [string]$TemplatePath,
        [string]$DestinationPath,
        [hashtable]$Tokens
    )

    $content = Get-Content -Raw -LiteralPath $TemplatePath
    foreach ($key in $Tokens.Keys) {
        $content = $content.Replace("[$key]", [string]$Tokens[$key])
    }

    $parent = Split-Path -Parent $DestinationPath
    New-Item -ItemType Directory -Force -Path $parent | Out-Null
    Set-Content -LiteralPath $DestinationPath -Value $content -Encoding UTF8
}
```

### Pattern 4: “Register by Convention” with Mandatory Reconfigure
**What:** The repo root already auto-discovers `plugins/*/CMakeLists.txt`. Registration should happen by creating a valid plugin directory under `plugins/` and then rerunning CMake configure.
**When to use:** Always in this repo. Do not mutate the root `CMakeLists.txt` unless the auto-discovery pattern is deliberately removed first.
**Example:**
```powershell
# Source: repo CMakeLists.txt + CMake presets manual
cmake --preset windows-vs2022 -DJUCE_PATH="C:/SDKs/JUCE"
# or
cmake --preset macos-default -DJUCE_PATH="/Applications/JUCE"
```

### Pattern 5: Selective Elevation at the Smallest Boundary
**What:** Keep the main session non-elevated. Only elevate the exact operation that writes to protected locations.
**When to use:** Installing JUCE to `C:\SDKs\JUCE` or `/Applications/JUCE`, installing PowerShell on macOS, or machine-scope package installs.
**Example:**
```powershell
# Source: Start-Process docs + about_Requires
function Invoke-WindowsElevation {
    param([string]$FilePath, [string[]]$ArgumentList)

    $proc = Start-Process -FilePath $FilePath -ArgumentList $ArgumentList -Verb RunAs -Wait -PassThru
    if ($proc.ExitCode -ne 0) {
        throw "Elevated command failed with exit code $($proc.ExitCode)."
    }
}
```

### Anti-Patterns to Avoid
- **Whole-script elevation:** `#Requires -RunAsAdministrator` elevates the entire Windows session and is ignored on non-Windows. It defeats the “elevate only when needed” requirement.
- **Root CMake mutation for plugin registration:** The repo already auto-discovers plugins. Editing the root file adds merge risk for no gain.
- **WebView as the default scaffold:** It couples bootstrap success to extra Windows/macOS browser plumbing that the phase does not provision.
- **Regex-based CMake parsing for everything:** Use a stable template and repo conventions; only inspect the root CMake file to assert the auto-discovery contract still exists.
- **Assuming `setup-sharing.ps1` is cross-platform because it is written in PowerShell:** the current script is Windows-specific in both paths and link strategy.

## Don't Hand-Roll

| Problem | Don't Build | Use Instead | Why |
|---|---|---|---|
| Windows package installation | Custom MSI/EXE detection matrix | `winget install --id ... -e --source winget` | Exact IDs, silent flags, and agreement handling are already standardized. |
| Visual Studio detection | Registry scraping / PATH guessing | `vswhere.exe` and the existing `Get-VsInstallationPath` / `Get-MsBuildPath` helpers | This is already the repo pattern and the supported Windows discovery path. |
| Shared CMake CLI flags | Ad-hoc string concatenation in every script | `CMakePresets.json` + host-specific preset names | Centralizes generator, arch, binaryDir, and cache variables. |
| JUCE provisioning metadata | “latest master” or manual folder copy | Pinned stable tag clone at default path | Reproducible, inspectable, idempotent, and aligns with Git being a required dependency anyway. |
| Plugin registration | Editing root `CMakeLists.txt` | Existing `plugins/*` auto-discovery + mandatory reconfigure | The repo already implements convention-based discovery. |
| Default UI bootstrap | WebView asset/resource bootstrap | Minimal JUCE editor or existing headless template | Avoids early WebView2/browser dependency failures in the installer phase. |
| Cross-platform privilege logic | Custom token manipulation / shell hacks | `Start-Process -Verb RunAs` on Windows, `sudo` for the exact macOS command | Supported, predictable, and minimal. |

**Key insight:** This phase should not invent an installer ecosystem. It should compose the platform-native package managers, the repo’s existing automation helpers, and JUCE/CMake’s existing conventions.

## Common Pitfalls

### Pitfall 1: Promise “clone and run install.ps1” on fresh macOS
**What goes wrong:** A fresh macOS machine cannot run `scripts/install.ps1` if `pwsh` is not installed yet.
**Why it happens:** PowerShell 7 is not preinstalled on macOS; Microsoft documents a separate installation flow before `pwsh` can be run.
**How to avoid:** Treat `pwsh` as a documented prerequisite on macOS, or add a thin shell bootstrapper. Do not pretend the PowerShell file alone is sufficient on a clean Mac.
**Warning signs:** README says “run `pwsh -File scripts/install.ps1`” but there is no prior step for machines without `pwsh`.

### Pitfall 2: Validate configure without validating the compiler toolchain
**What goes wrong:** `cmake` exists, JUCE exists, but configure still fails because MSVC or Xcode CLT/Xcode is missing.
**Why it happens:** JUCE’s CMake docs explicitly require both CMake and a platform toolchain.
**How to avoid:** Add `Ensure-BuildToolchain` as a first-class dependency check. Windows must detect VS 2022 Native Desktop; macOS must detect Xcode CLT or Xcode.
**Warning signs:** `cmake` is present but `vswhere` / `MSBuild` or `xcode-select -p` fails.

### Pitfall 3: Invoke current `setup-sharing.ps1` unmodified on macOS
**What goes wrong:** The script assumes Windows-specific paths and NTFS junction behavior.
**Why it happens:** The current implementation uses `USERPROFILE`, `.copilot\\config.json`, and junction-based Codex linking.
**How to avoid:** Either refactor `setup-sharing.ps1` into cross-platform adapters first, or gate the Windows-only substeps and provide a macOS-safe branch.
**Warning signs:** Code refers to `New-Item -ItemType Junction`, backslash-only config paths, or Windows home conventions during macOS execution.

### Pitfall 4: Use `#Requires -RunAsAdministrator`
**What goes wrong:** The entire Windows session must be elevated, while macOS ignores that requirement entirely.
**Why it happens:** `#Requires -RunAsAdministrator` is global to the script and does not express selective privilege boundaries.
**How to avoid:** Require `#Requires -Version 7` and `#Requires -PSEdition Core`, then elevate only the exact protected step.
**Warning signs:** The script immediately fails unless launched as Administrator, even when the current run only needs read/probe operations.

### Pitfall 5: Forget that `Start-Process` is async by default and `-Verb` is Windows-only
**What goes wrong:** The installer continues before an elevated child process finishes, or tries to use `-Verb RunAs` on macOS.
**Why it happens:** `Start-Process` launches asynchronously unless `-Wait` is used, and `-Verb` does not apply on non-Windows.
**How to avoid:** Always pair Windows elevation with `-Wait -PassThru`; on macOS use `sudo` on the exact native command.
**Warning signs:** Race conditions after installation steps, or macOS branch code that still calls `Start-Process -Verb RunAs`.

### Pitfall 6: Scaffold a WebView-oriented plugin as the bootstrap default
**What goes wrong:** The generated plugin needs extra browser/WebView dependencies before the installer has even validated the core environment.
**Why it happens:** JUCE’s plugin/browser features add more moving parts than a minimal plugin skeleton.
**How to avoid:** Default to a minimal editor or the existing headless pattern. Let later phases add WebView UI intentionally.
**Warning signs:** Generated `CMakeLists.txt` contains browser-related flags or the template requires JS/CSS assets not listed in the phase scope.

### Pitfall 7: Add a plugin and forget to re-run configure
**What goes wrong:** The new plugin exists on disk, but the current build tree never sees it.
**Why it happens:** The root repo discovers plugin directories during configure time, not magically at runtime.
**How to avoid:** End the installer with a forced configure pass against the selected preset.
**Warning signs:** Plugin folder exists under `plugins/`, but the build tree still contains only the previous targets.

### Pitfall 8: Break on macOS because of casing and path assumptions
**What goes wrong:** Template files or module paths work on Windows but fail on macOS due to filename casing mismatches.
**Why it happens:** PowerShell on Unix-like systems follows the platform’s case-sensitive filesystem behavior.
**How to avoid:** Use correct casing in every template path, `Import-Module`, and file copy operation; prefer `-LiteralPath`.
**Warning signs:** A file copy or module import works on Windows and immediately fails on macOS with “not found”.

## Code Examples

Verified patterns adapted to this repo:

### Cross-Platform Script Header
```powershell
#Requires -Version 7
#Requires -PSEdition Core

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
$PSNativeCommandUseErrorActionPreference = $true

if (-not ($IsWindows -or $IsMacOS)) {
    throw 'Phase 5 supports Windows and macOS only.'
}
```

### Shared CMake Presets Without Raising the Floor Above JUCE
```json
{
  "version": 3,
  "configurePresets": [
    {
      "name": "windows-vs2022",
      "generator": "Visual Studio 17 2022",
      "architecture": "x64",
      "binaryDir": "${sourceDir}/build/windows-vs2022",
      "condition": { "type": "equals", "lhs": "${hostSystemName}", "rhs": "Windows" },
      "cacheVariables": {
        "JUCE_PATH": "C:/SDKs/JUCE"
      }
    },
    {
      "name": "macos-default",
      "generator": "Ninja",
      "binaryDir": "${sourceDir}/build/macos-default",
      "condition": { "type": "equals", "lhs": "${hostSystemName}", "rhs": "Darwin" },
      "cacheVariables": {
        "JUCE_PATH": "/Applications/JUCE"
      }
    }
  ],
  "buildPresets": [
    { "name": "windows-vs2022-release", "configurePreset": "windows-vs2022", "configuration": "Release" },
    { "name": "macos-default-release", "configurePreset": "macos-default", "configuration": "Release" }
  ]
}
```

### Minimal Plugin CMake Template for This Repo
```cmake
cmake_minimum_required(VERSION 3.15)

if(WIN32)
    set(MYPLUGIN_FORMATS VST3 Standalone)
else()
    set(MYPLUGIN_FORMATS VST3 AU Standalone)
endif()

juce_add_plugin(MyPlugin
    COMPANY_NAME "YourCompany"
    PLUGIN_MANUFACTURER_CODE Manu
    PLUGIN_CODE MyPl
    FORMATS ${MYPLUGIN_FORMATS}
    PRODUCT_NAME "MyPlugin"
)

target_sources(MyPlugin PRIVATE
    Source/PluginProcessor.cpp
    Source/PluginEditor.cpp
)

target_include_directories(MyPlugin PRIVATE Source)

target_link_libraries(MyPlugin
    PRIVATE
        juce::juce_audio_basics
        juce::juce_audio_devices
        juce::juce_audio_formats
        juce::juce_audio_plugin_client
        juce::juce_audio_processors
        juce::juce_audio_utils
        juce::juce_core
        juce::juce_data_structures
        juce::juce_dsp
        juce::juce_events
        juce::juce_graphics
        juce::juce_gui_basics
        juce::juce_gui_extra
    PUBLIC
        juce::juce_recommended_config_flags
        juce::juce_recommended_lto_flags
        juce::juce_recommended_warning_flags
)

juce_generate_juce_header(MyPlugin)

target_compile_definitions(MyPlugin
    PUBLIC
        JUCE_VST3_CAN_REPLACE_VST2=0
)
```

### Pinned JUCE Provisioning
```powershell
function Install-JucePinned {
    param(
        [string]$Destination,
        [string]$Version = '8.0.12'
    )

    if (Test-Path -LiteralPath $Destination) {
        return
    }

    git clone --branch $Version --depth 1 https://github.com/juce-framework/JUCE.git $Destination
}
```

## State of the Art

| Old Approach | Current Approach | When Changed | Impact |
|---|---|---|---|
| Projucer-first project generation | CMake-first JUCE projects with `juce_add_plugin` | Current JUCE docs and examples | New scaffold should generate CMake-native plugin projects, not `.jucer` files. |
| Hand-written per-machine CMake CLI flags | Checked-in `CMakePresets.json` + optional `CMakeUserPresets.json` | CMake 3.19+; now standard across CLI and IDEs | Better sharing, less command drift, easier validation in scripts. |
| “Install everything as admin first” | Non-elevated orchestration with small elevated substeps | Current PowerShell / package-manager practice | Matches the phase requirement to prompt only when needed. |
| “Clone latest JUCE master/develop” | Pin a stable release tag by default | Ongoing ecosystem best practice | Reproducible scaffolding instead of silent drift. |
| Auto-install plugin after build for validation | Configure-only validation in the scaffolder phase | Repo-specific requirement and JUCE install-copy caveats | Avoids permission failures and keeps Phase 5 focused on project creation. |

**Deprecated / outdated for this phase:**
- Using Projucer as the scaffolding output.
- Treating `cmake --preset` as optional “nice to have” instead of the shared config contract.
- Baking WebView/browser integration into the default generated skeleton.
- Assuming the existing Windows `setup-sharing.ps1` already counts as a macOS implementation.

## Open Questions

1. **How will macOS launch `install.ps1` on a truly fresh machine?**
   - What we know: Microsoft’s official macOS flow installs PowerShell first, then users run `pwsh`.
   - What’s unclear: Whether the product accepts “PowerShell 7 is a documented macOS prerequisite” or needs a thin shell/bootstrap wrapper.
   - Recommendation: Resolve this before planning. It materially affects README Quick Start and the first-run UX.

2. **What is the macOS-safe equivalent of the current `setup-sharing.ps1` behavior?**
   - What we know: The current script is Windows-oriented and built around NTFS junctions and Windows config paths.
   - What’s unclear: Whether macOS should get symlink-based Codex sharing, Copilot config updates, Gemini setup, or a reduced subset.
   - Recommendation: Make macOS support explicit in the plan instead of assuming parity already exists.

## Sources

### Primary (HIGH confidence)
- Project local: `D:\ProyectosDesarrollo\plugin-freedom-system\CMakeLists.txt` - confirmed root plugin auto-discovery and current `JUCE_PATH` architecture.
- Project local: `D:\ProyectosDesarrollo\plugin-freedom-system\scripts\setup-windows.ps1` - confirmed current output style and existing dependency-check pattern.
- Project local: `D:\ProyectosDesarrollo\plugin-freedom-system\scripts\setup-sharing.ps1` - confirmed current multi-agent setup is Windows-oriented.
- Project local: `D:\ProyectosDesarrollo\plugin-freedom-system\scripts\lib\windows-automation.psm1` - confirmed existing Windows helpers for tool detection/elevation.
- Project local: `D:\ProyectosDesarrollo\plugin-freedom-system\plugins\TEMPLATE-HEADLESS-EDITOR\README.md` - confirmed existing template precedent.
- JUCE CMake API: https://raw.githubusercontent.com/juce-framework/JUCE/master/docs/CMake%20API.md - checked minimum CMake version, `add_subdirectory`, `find_package`, `JUCE_COPY_PLUGIN_AFTER_BUILD`, `NEEDS_WEBVIEW2`, and plugin format behavior.
- CMake presets manual: https://cmake.org/cmake/help/latest/manual/cmake-presets.7.html - checked shared preset model, schema version boundaries, `condition`, `${hostSystemName}`, and why `workflowPresets` would raise the CMake floor to 3.25.
- PowerShell automatic variables: https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.core/about/about_automatic_variables?view=powershell-7.5 - checked `$IsWindows`, `$IsMacOS`, and `$LASTEXITCODE`.
- PowerShell `about_Requires`: https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.core/about/about_requires?view=powershell-7.5 - checked `#Requires -PSEdition Core` and `-RunAsAdministrator` behavior.
- PowerShell `Start-Process`: https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.management/start-process?view=powershell-7.5 - checked async default, `-Wait`, `-PassThru`, and Windows-only `-Verb`.
- PowerShell on macOS: https://learn.microsoft.com/en-us/powershell/scripting/install/install-powershell-on-macos?view=powershell-7.5 - checked supported install methods and `pwsh` entrypoint on macOS.
- PowerShell non-Windows differences: https://learn.microsoft.com/en-us/powershell/scripting/whats-new/unix-support?view=powershell-7.5 - checked execution policy and case-sensitivity behavior on macOS/Linux.
- WinGet install docs: https://learn.microsoft.com/en-us/windows/package-manager/winget/install - checked exact-ID installation flags and agreement flags.
- Microsoft Windows C++ tooling example: https://learn.microsoft.com/en-us/windows/apps/dev-tools/winapp-cli/guides/cpp - checked current `winget` examples for CMake and VS Native Desktop workload.
- Homebrew installation docs: https://docs.brew.sh/Installation - checked supported default prefixes and Xcode CLT requirement.
- Homebrew formulae: https://formulae.brew.sh/formula/git and https://formulae.brew.sh/formula/cmake - checked install commands and current stable versions.

### Secondary (MEDIUM confidence)
- Git clone docs: https://git-scm.com/docs/git-clone - checked `--branch` and `--depth` semantics for pinned shallow clones.
- JUCE releases: https://github.com/juce-framework/JUCE/releases - checked current latest stable tag (`8.0.12`) from the latest-release redirect and release page.

### Tertiary (LOW confidence)
- None.

## Metadata

**Confidence breakdown:**
- Standard stack: HIGH - grounded in official CMake/JUCE/PowerShell/Homebrew/Microsoft docs plus repo-local constraints.
- Architecture: MEDIUM - strongly supported by repo structure and official tooling docs, but the macOS bootstrap and macOS multi-agent setup decisions are still unresolved product constraints.
- Pitfalls: HIGH - backed by official platform behavior and direct inspection of repo scripts.

**Research date:** 2026-04-03
**Valid until:** 2026-05-03
