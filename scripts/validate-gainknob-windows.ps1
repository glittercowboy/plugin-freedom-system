<#
.SYNOPSIS
    End-to-end Windows validation script for GainKnob VST3 plugin.
    Runs 5 phases: prerequisites → configure → build → install → pluginval.

.DESCRIPTION
    This script validates the complete Windows build and install pipeline for GainKnob.
    Each phase prints PASS or FAIL. If a phase fails with unclear cause, the script
    exits non-zero with a STOP message.

.EXAMPLE
    pwsh -File .\scripts\validate-gainknob-windows.ps1
#>

param()

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

# ============================================================
# Helpers
# ============================================================

function Write-Phase { param([int]$n, [string]$msg) Write-Host "`n=== Phase ${n}: $msg ===" -ForegroundColor Cyan }
function Write-Pass  { param([string]$msg) Write-Host "  [PASS] $msg" -ForegroundColor Green }
function Write-Fail  { param([string]$msg) Write-Host "  [FAIL] $msg" -ForegroundColor Red }
function Write-Info  { param([string]$msg) Write-Host "  [INFO] $msg" -ForegroundColor Yellow }

function Stop-WithMessage {
    param([int]$phaseNum, [string]$detail)
    Write-Host "`nSTOP: Phase $phaseNum failed — review output above and consult user before proceeding." -ForegroundColor Red
    Write-Host "  Detail: $detail" -ForegroundColor Red
    exit 1
}

$overallPass = $true

# ============================================================
# Phase 1: Prerequisites
# ============================================================
Write-Phase 1 "Prerequisites"

# 1a. cmake >= 3.22
try {
    $cmakeVerRaw = & cmake --version 2>&1 | Select-Object -First 1
    if ($cmakeVerRaw -match 'cmake version (\d+)\.(\d+)') {
        $maj = [int]$Matches[1]; $min = [int]$Matches[2]
        if ($maj -gt 3 -or ($maj -eq 3 -and $min -ge 22)) {
            Write-Pass "cmake $cmakeVerRaw"
        } else {
            Write-Fail "cmake version too old: $cmakeVerRaw (need >= 3.22)"
            $overallPass = $false
        }
    } else {
        Write-Fail "Could not parse cmake version: $cmakeVerRaw"
        $overallPass = $false
    }
} catch {
    Write-Fail "cmake not found in PATH. Install cmake 3.22+ and retry."
    $overallPass = $false
}

# 1b. pluginval.exe accessible
$pluginvalExe = $null
$pluginvalCandidates = @(
    "$env:USERPROFILE\bin\pluginval.exe",
    "$env:LOCALAPPDATA\Programs\pluginval\pluginval.exe",
    "C:\tools\pluginval\pluginval.exe",
    "pluginval.exe"   # Already on PATH
)
foreach ($candidate in $pluginvalCandidates) {
    if (Get-Command $candidate -ErrorAction SilentlyContinue) {
        $pluginvalExe = $candidate; break
    }
    if (Test-Path $candidate) {
        $pluginvalExe = $candidate; break
    }
}
if ($pluginvalExe) {
    Write-Pass "pluginval found: $pluginvalExe"
} else {
    Write-Fail "pluginval.exe not found. Download from https://github.com/Tracktion/pluginval/releases and place on PATH."
    $overallPass = $false
}

# 1c. WebView2 Runtime registry check
$wv2Key = 'HKLM:\SOFTWARE\WOW6432Node\Microsoft\EdgeUpdate\Clients\{F3017226-FE2A-4295-8BDF-00C3A9A7E4C5}'
$wv2KeyUser = 'HKCU:\SOFTWARE\Microsoft\EdgeUpdate\Clients\{F3017226-FE2A-4295-8BDF-00C3A9A7E4C5}'
if ((Test-Path $wv2Key) -or (Test-Path $wv2KeyUser)) {
    Write-Pass "WebView2 Runtime detected in registry"
} else {
    # Not fatal — plugin may still work if Edge is installed
    Write-Info "WebView2 Runtime registry key not found. Plugin may still work if Microsoft Edge is installed."
    Write-Info "If WebView2 fails at runtime, download from https://developer.microsoft.com/microsoft-edge/webview2/"
}

if (-not $overallPass) {
    Stop-WithMessage 1 "One or more prerequisites are missing. Fix them before continuing."
}
Write-Pass "Phase 1 complete"

# ============================================================
# Phase 2: cmake --preset windows-vs2022
# ============================================================
Write-Phase 2 "CMake Configure (windows-vs2022)"

# Check JUCE path
$jucePath = "C:\SDKs\JUCE"
if (-not (Test-Path $jucePath)) {
    Write-Fail "JUCE not found at $jucePath. Set JUCE_PATH via cmake cache or install JUCE."
    Stop-WithMessage 2 "JUCE_PATH ($jucePath) does not exist"
}

try {
    Write-Info "Running: cmake --preset windows-vs2022"
    $configOutput = & cmake --preset windows-vs2022 2>&1
    $configOutput | ForEach-Object { Write-Host "    $_" }
    if ($LASTEXITCODE -eq 0) {
        Write-Pass "cmake --preset windows-vs2022 succeeded"
    } else {
        Write-Fail "cmake configure exited with code $LASTEXITCODE"
        Stop-WithMessage 2 "cmake configure failed (exit $LASTEXITCODE)"
    }
} catch {
    Write-Fail "cmake configure threw exception: $_"
    Stop-WithMessage 2 "cmake configure threw exception: $_"
}

# ============================================================
# Phase 3: cmake --build --preset build-gainknob-vs
# ============================================================
Write-Phase 3 "Build GainKnob_VST3 (build-gainknob-vs)"

try {
    Write-Info "Running: cmake --build --preset build-gainknob-vs"
    $buildOutput = & cmake --build --preset build-gainknob-vs 2>&1
    $buildOutput | ForEach-Object { Write-Host "    $_" }
    if ($LASTEXITCODE -ne 0) {
        Write-Fail "cmake build exited with code $LASTEXITCODE"
        Stop-WithMessage 3 "cmake build failed (exit $LASTEXITCODE)"
    }
} catch {
    Write-Fail "cmake build threw exception: $_"
    Stop-WithMessage 3 "cmake build threw exception: $_"
}

# Locate GainKnob.vst3 artifact
$artifactSearch = Get-ChildItem -Path "build\windows-vs2022" -Filter "GainKnob.vst3" -Recurse -ErrorAction SilentlyContinue |
    Where-Object { $_.PSIsContainer } |
    Select-Object -First 1

if ($artifactSearch) {
    $vst3Artifact = $artifactSearch.FullName
    Write-Pass "VST3 artifact found: $vst3Artifact"
} else {
    Write-Fail "GainKnob.vst3 not found in build\windows-vs2022. Build may have failed silently."
    Stop-WithMessage 3 "GainKnob.vst3 artifact not found after build"
}

# ============================================================
# Phase 4: Install to standard Windows VST3 folder
# ============================================================
Write-Phase 4 "Install GainKnob.vst3"

$vst3Dest = Join-Path $env:ProgramFiles 'Common Files\VST3'
$installedVst3 = Join-Path $vst3Dest "GainKnob.vst3"

# Create destination directory if needed
if (-not (Test-Path $vst3Dest)) {
    try {
        New-Item -ItemType Directory -Force -Path $vst3Dest | Out-Null
        Write-Info "Created VST3 directory: $vst3Dest"
    } catch {
        Write-Fail "Could not create ${vst3Dest}: $_"
        Stop-WithMessage 4 "Cannot create VST3 install directory: $_"
    }
}

# Remove old version if present
if (Test-Path $installedVst3) {
    Write-Info "Removing old GainKnob.vst3 from $vst3Dest"
    Remove-Item -Recurse -Force $installedVst3
}

# Copy bundle
try {
    Copy-Item -Recurse -Force $vst3Artifact $vst3Dest
    if (Test-Path $installedVst3) {
        Write-Pass "Installed: $installedVst3"
    } else {
        Write-Fail "Copy succeeded but $installedVst3 not found afterward"
        Stop-WithMessage 4 "Installation copy did not produce expected file"
    }
} catch {
    Write-Fail "Copy failed: $_"
    Stop-WithMessage 4 "VST3 copy threw exception: $_"
}

# ============================================================
# Phase 5: pluginval
# ============================================================
Write-Phase 5 "pluginval validation"

if (-not $pluginvalExe) {
    Write-Fail "pluginval not available (failed in Phase 1)"
    Stop-WithMessage 5 "pluginval.exe was not found; cannot validate"
}

try {
    Write-Info "Running: $pluginvalExe --validate `"$installedVst3`" --skip-gui-tests --strictness-level 5 --timeout-ms 180000"
    $valOutput = & $pluginvalExe --validate "$installedVst3" --skip-gui-tests --strictness-level 5 --timeout-ms 180000 2>&1
    $valOutput | ForEach-Object { Write-Host "    $_" }

    if ($LASTEXITCODE -eq 0) {
        Write-Pass "pluginval --skip-gui-tests PASSED"
    } else {
        Write-Fail "pluginval exited with code $LASTEXITCODE"
        Stop-WithMessage 5 "pluginval returned non-zero exit ($LASTEXITCODE) — review output above"
    }
} catch {
    Write-Fail "pluginval threw exception: $_"
    Stop-WithMessage 5 "pluginval threw exception: $_"
}

# ============================================================
# Summary
# ============================================================
Write-Host ("`n" + ("=" * 60)) -ForegroundColor Cyan
Write-Host "VALIDATION COMPLETE" -ForegroundColor Green
Write-Host ""
Write-Host "  Phase 1 (Prerequisites):  PASS"
Write-Host "  Phase 2 (Configure):      PASS"
Write-Host "  Phase 3 (Build):          PASS"
Write-Host "  Phase 4 (Install):        PASS  -> $installedVst3"
Write-Host "  Phase 5 (pluginval):      PASS"
Write-Host ""
Write-Host "GainKnob.vst3 is ready for DAW verification." -ForegroundColor Green
exit 0
