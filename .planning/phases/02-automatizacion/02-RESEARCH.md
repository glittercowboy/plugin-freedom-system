# Phase 2 Research: Automatizacion (Bash -> PowerShell)

## User Constraints

- No `CONTEXT.md` found for this phase (no additional user-locked decisions beyond repo docs).
- Hard constraint from requirements: **R4.1 "Cero cambios destructivos en la logica de macOS"**. Treat this as: keep `scripts/build-and-install.sh` behavior intact and implement Windows automation in **new** PowerShell scripts.

<phase_requirements>

## Phase Requirements

| ID | Description | Research Support |
|---|---|---|
| R2.1 | Script `scripts/build-and-install.ps1` que replique la logica de 7 fases del original. | Extracted the exact 7-phase pipeline + artifact/paths from `scripts/build-and-install.sh` and mapped each phase to Windows equivalents/behavioral contracts. |
| R2.2 | Manejo de errores nativo de PS y salida formateada para Claude Code. | PowerShell-native error model (terminating vs non-terminating), stream usage, and native-exit-code handling patterns documented; recommended console+log formatting conventions that match existing system conventions. |
| R2.3 | Deteccion de herramientas (VS2022, CMake, pluginval) en el PATH. | Prescribed detection approach: `Get-Command` first, `vswhere.exe` for VS/MSBuild discovery, pluginval discovery via PATH/known install methods. |
| R4.1 | Cero cambios destructivos en la logica de macOS. | Explicit architecture: add PS scripts without modifying existing bash/mac pipelines. |

</phase_requirements>

## Standard Stack

- PowerShell: **PowerShell 7.3+** (recommended) to have documented native command argument passing controls via `$PSNativeCommandArgumentPassing`. (HIGH)
- PowerShell error discipline:
  - `Set-StrictMode -Version Latest` (HIGH)
  - `$ErrorActionPreference = 'Stop'` (HIGH)
  - `$PSNativeCommandUseErrorActionPreference = $true` for native tools like `cmake`/`pluginval` (HIGH, Microsoft docs) but still explicitly check `$LASTEXITCODE` after each native call (MEDIUM: see pitfalls).
- Build tooling:
  - Visual Studio 2022 (MSVC) and MSBuild, discovered via `vswhere.exe` (HIGH)
  - CMake CLI (HIGH)
  - Ninja CLI only if generator requires it (MEDIUM; depends on chosen generator)
- Validation tooling:
  - `pluginval.exe` (Tracktion pluginval), supports CLI validation and exit codes (HIGH)
- Data/utility primitives:
  - JSON: `ConvertFrom-Json`, `ConvertTo-Json -Depth <N>` (HIGH)
  - Hashing: `Get-FileHash -Algorithm SHA256` (HIGH)
  - Time: `[DateTimeOffset]::UtcNow` + ISO strings for cache timestamps (HIGH)

## Architecture Patterns

### 1. Mirror the Bash Script as a 7-Phase State Machine

The existing bash pipeline is the contract. It has:

- Phase 1: preflight validation (plugin dir, CMakeLists, tool presence)
- Phase 2: configure/build (one-time configure unless `--reconfigure`, then parallel build targets)
- Phase 3: parse `PRODUCT_NAME` from plugin CMakeLists
- Phase 4: remove old installed versions
- Phase 5: install new versions from build artefacts
- Phase 6: clear DAW caches
- Phase 7: verification (existence + freshness checks)

PowerShell port should preserve:

- Same phase boundaries and reporting (phase headings, step-by-step progress)
- Same flags and semantics (`dry-run`, `no-install`, `verbose`, `reconfigure`)
- Same logging model (dedicated log file per plugin invocation, including executed commands)

Source of truth: `scripts/build-and-install.sh`.

### 2. Avoid `Invoke-Expression`; Use Structured Native Invocation

In bash, `execute()` uses `eval`. In PowerShell, **do not** use `Invoke-Expression` because:

- It is fragile with quoting and spaces.
- It is harder to reason about and safer alternatives exist.

Pattern to use:

- Build native command as `(exe, argument array)`.
- Execute with `& $exe @args`.
- Capture and check `$LASTEXITCODE` immediately after the native command finishes.

### 3. Make Logging a First-Class Concern

Match the bash behavior: write both console output and a log file.

Recommended pattern:

- Precompute log file path: `logs/<PluginName>/build_YYYYMMDD_HHMMSS.log`
- Provide a `Write-Log` helper that:
  - writes a formatted line to console
  - appends the same line to the log file (UTF-8)
- Provide an `Invoke-Native` helper that:
  - logs `$ <commandline>`
  - runs the tool
  - tees stdout/stderr into the log file in verbose mode (or always if desired)

### 4. Windows-Specific Phase Semantics

The Windows port must adapt formats:

- Phase 2 build targets:
  - Keep using CMake `--target` naming consistent with JUCE CMake (`<PluginName>_VST3`, `<PluginName>_AU`, etc.) where applicable.
  - On Windows, AU is typically not produced; treat AU as "not applicable" and do not fail on missing AU unless project explicitly builds it.
- Phase 4/5 install paths:
  - VST3 system path: `C:\Program Files\Common Files\VST3` (HIGH, Steinberg doc)
  - Installation into that directory typically requires elevated permissions; script should:
    - detect lack of admin
    - fail with an actionable message (do not silently "succeed")
    - optionally support an override `-Vst3InstallDir` for dev workflows
- Phase 6 cache clearing:
  - Keep Phase 6 present but default to conservative behavior:
    - clear only known-safe DAW caches if their paths are present
    - otherwise log "skipped" instead of guessing paths

### 5. Tool Detection Pattern (R2.3)

Prescribe a strict order:

1. `Get-Command <tool> -ErrorAction SilentlyContinue`
2. For Visual Studio/MSBuild: `vswhere.exe` query to locate installation/MSBuild (do not assume MSBuild is in PATH)
3. For pluginval: check:
   - `Get-Command pluginval.exe`
   - configured path in `.claude/system-config.json` if present
   - common install channels (e.g., Chocolatey) or user-provided override

## Don't Hand-Roll

- Visual Studio discovery:
  - Use `vswhere.exe` rather than registry scraping. (HIGH)
- Cryptographic hashing:
  - Use `Get-FileHash -Algorithm SHA256` rather than implementing SHA-256. (HIGH)
- JSON parsing/writing:
  - Use `ConvertFrom-Json` / `ConvertTo-Json -Depth ...` rather than regex or manual string concat. (HIGH)
- Date/time math for cache expiration:
  - Use `[DateTimeOffset]` / `.AddHours()` rather than parsing ISO strings manually. (HIGH)
- Native command argument quoting:
  - Pass arguments as arrays and avoid building a single command string; do not rely on `Invoke-Expression`. (HIGH)

## Common Pitfalls

- Native command failures are not automatically terminating errors.
  - Even with `$ErrorActionPreference = 'Stop'`, you must either set `$PSNativeCommandUseErrorActionPreference = $true` or explicitly check `$LASTEXITCODE` after native commands like `cmake.exe`. (HIGH, Microsoft docs)
- `$LASTEXITCODE` can become empty when you pipe a native command to a pipeline that stops early.
  - Example: `cmd /c '... & exit 42' | Select-Object -First 1` results in `$LASTEXITCODE` being empty in practice. Avoid using `Select-Object -First` on native command output when you need the exit code. (HIGH, verified locally)
- `ConvertTo-Json` truncation:
  - Default depth is too low for nested objects; always pass `-Depth` for the validation cache schema. (HIGH)
- PowerShell 7.3 native argument passing breaking change:
  - `$PSNativeCommandArgumentPassing` affects how arguments are parsed/passed; lock behavior explicitly at script start if you see weird quoting/splitting with CMake/tooling. (HIGH, Microsoft docs)
- Installing into `C:\Program Files\...` often requires admin:
  - `Copy-Item` will fail or partially copy unless elevated. Detect and stop early with a clear message. (HIGH)
- Generator-specific configuration:
  - Ninja is single-config (use `-DCMAKE_BUILD_TYPE=Release` at configure).
  - Visual Studio generator is multi-config (use `--config Release` at build).
  - Mixing the two patterns leads to "it built Debug" or missing artefacts. (MEDIUM)

## Code Examples

### Script Skeleton: Strict Mode, Error Policy, Main Try/Catch

```powershell
[CmdletBinding()]
param(
  [Parameter(Mandatory)]
  [string] $PluginName,

  [switch] $DryRun,
  [switch] $NoInstall,
  [switch] $Reconfigure,

  # Optional overrides (recommended)
  [string] $ConfigPath = ".planning/config.json",
  [string] $Vst3InstallDir
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

# Make native command failures surface as errors (still check $LASTEXITCODE explicitly).
$PSNativeCommandUseErrorActionPreference = $true

try {
  Main
  exit 0
} catch {
  Write-Error $_
  exit 1
}
```

### Logging Helpers

```powershell
function New-LogFilePath([string] $PluginName) {
  $logDir = Join-Path -Path "logs" -ChildPath $PluginName
  New-Item -ItemType Directory -Force -Path $logDir | Out-Null
  $ts = Get-Date -Format "yyyyMMdd_HHmmss"
  return (Join-Path $logDir "build_$ts.log")
}

function Write-Log([string] $LogFile, [string] $Level, [string] $Message) {
  $line = switch ($Level) {
    "INFO" { "-> $Message" }
    "OK"   { "[OK] $Message" }
    "WARN" { "[WARN] $Message" }
    "ERR"  { "[ERR] $Message" }
    default { "$Level $Message" }
  }
  $line | Tee-Object -FilePath $LogFile -Append
}
```

### Native Command Invocation (No `Invoke-Expression`)

```powershell
function Invoke-Native(
  [string] $LogFile,
  [string] $Exe,
  [string[]] $Args,
  [switch] $DryRun
) {
  # Log a readable command line for debugging.
  $pretty = ($Args | ForEach-Object { if ($_ -match '\s') { '"' + $_ + '"' } else { $_ } })
  Write-Log $LogFile "INFO" ("$ $Exe " + ($pretty -join " "))

  if ($DryRun) { return }

  & $Exe @Args 2>&1 | Tee-Object -FilePath $LogFile -Append
  $code = $LASTEXITCODE
  if ($code -ne 0) {
    throw "Native command failed with exit code $code: $Exe"
  }
}
```

### VS2022/MSBuild Discovery via vswhere (Preflight)

```powershell
function Get-VsInstallationPath() {
  $vswhere = Join-Path ${env:ProgramFiles(x86)} "Microsoft Visual Studio\Installer\vswhere.exe"
  if (-not (Test-Path -LiteralPath $vswhere)) {
    throw "vswhere.exe not found at expected path: $vswhere (install VS 2022 / Build Tools)"
  }
  $path = & $vswhere -latest -products * -property installationPath
  if (-not $path) { throw "No Visual Studio installation found via vswhere.exe" }
  return $path.Trim()
}
```

### PRODUCT_NAME Extraction (Mirror Bash Semantics)

```powershell
function Get-ProductName([string] $PluginName, [string] $LogFile) {
  $cmake = Join-Path "plugins" $PluginName "CMakeLists.txt"
  $raw = Get-Content -Raw -LiteralPath $cmake

  $m = [regex]::Match($raw, 'PRODUCT_NAME\s+\"([^\"]+)\"')
  if (-not $m.Success) {
    Write-Log $LogFile "WARN" "PRODUCT_NAME not found; using directory name as fallback"
    return $PluginName
  }
  return $m.Groups[1].Value
}
```

### Build + Artefacts Pathing (Based on Current Repo Layout)

From the bash script, expected Release artefacts are:

- `build/plugins/<PluginName>/<PluginName>_artefacts/Release/VST3/<ProductName>.vst3`
- `build/plugins/<PluginName>/<PluginName>_artefacts/Release/AU/<ProductName>.component` (mac only)

Use those same relative paths in the PS port, but treat AU as optional/non-applicable on Windows.

### Validation Cache Port (from `.claude/utils/validation-cache.sh`)

Minimum viable PowerShell port should provide equivalents:

- `Initialize-ValidationCache` (create `.claude/cache/validation-results.json` if missing)
- `Get-ValidationChecksum` (file -> SHA256)
- `Test-ValidationCacheHit` (validator+plugin+inputs)
- `Get-ValidationCachedResult`
- `Set-ValidationCacheResult` (with `expires_at`)
- `Clear-ValidationCache` (pattern support)
- `Remove-ExpiredCacheEntries`

Key implementation notes:

- Use `Get-FileHash -Algorithm SHA256` for checksums.
- Use `Get-Content -Raw` + `ConvertFrom-Json` and `ConvertTo-Json -Depth 16`.
- For glob inputs: expand with `Get-ChildItem -File -Recurse` only when explicitly intended; keep default expansion conservative to avoid slow scans.

## Confidence Assessment

| Area | Level | Reason |
|---|---|---|
| Windows VST3 install path | HIGH | Steinberg Help Center explicitly documents `C:\Program Files\Common Files\VST3`. |
| PowerShell error + native command handling knobs | HIGH | Microsoft Learn documents `$PSNativeCommandUseErrorActionPreference`, `$PSNativeCommandArgumentPassing`, and standard error streams. |
| pluginval CLI availability/installation options | HIGH | pluginval README documents `choco install pluginval` and headless CLI. |
| DAW cache clearing on Windows | LOW | DAW-specific caches vary widely; safest default is "no-op unless known path exists". |

## Notes / Sources (for planner verification)

```text
- scripts/build-and-install.sh (repo) for the 7-phase contract
- Microsoft Learn: about_Preference_Variables (PowerShell 7.5) for $PSNativeCommandArgumentPassing and $PSNativeCommandUseErrorActionPreference
- Steinberg Help Center: "VST plug-in locations on Windows" (updated 2025-07-10) for VST3 default path
- Tracktion pluginval: GitHub README for Windows install/CLI notes
```

