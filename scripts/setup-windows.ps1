#Requires -Version 5.1
<#
.SYNOPSIS
    Validates the Windows build environment for plugin-freedom-system.

.DESCRIPTION
    Checks that all required tools (cmake, git, JUCE) are present and
    generates the CMake cache for Visual Studio 2022. Any failed check
    exits with a non-zero code so CI pipelines can detect problems.

.PARAMETER JucePath
    Path to the JUCE framework root. Defaults to C:\SDKs\JUCE.

.PARAMETER BuildDir
    Directory for the CMake build tree. Defaults to .\build.

.PARAMETER SkipCmakeGen
    When set, skips the cmake cache generation step (checks tools only).

.EXAMPLE
    .\scripts\setup-windows.ps1
    .\scripts\setup-windows.ps1 -JucePath "D:\libs\JUCE"
#>

param(
    [string] $JucePath  = "C:\SDKs\JUCE",
    [string] $BuildDir  = ".\build",
    [switch] $SkipCmakeGen,
    [switch] $InstallWebView2
)

Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

# ---- helpers ----------------------------------------------------------------

function Write-Header {
    param([string]$Text)
    Write-Host ""
    Write-Host "=== $Text ===" -ForegroundColor Cyan
}

function Assert-CommandExists {
    param([string]$Command, [string]$Label)
    Write-Host "Checking $Label ... " -NoNewline
    $info = Get-Command $Command -ErrorAction SilentlyContinue
    if ($null -eq $info) {
        Write-Host "NOT FOUND" -ForegroundColor Red
        throw "$Label not found. Install it and ensure it is on PATH."
    }
    $ver = & $Command --version 2>&1 | Select-Object -First 1
    Write-Host "OK  ($ver)" -ForegroundColor Green
}

# ---- pre-requisite checks ---------------------------------------------------

Write-Header "Pre-requisite checks"

Assert-CommandExists "cmake" "CMake"
Assert-CommandExists "git"   "Git"

Write-Host "Checking JUCE at '$JucePath' ... " -NoNewline
if (-not (Test-Path $JucePath -PathType Container)) {
    Write-Host "NOT FOUND" -ForegroundColor Red
    throw "JUCE not found at '$JucePath'. " +
          "Install JUCE or pass -JucePath to point at the correct location."
}
Write-Host "OK" -ForegroundColor Green

# WebView2 SDK (NuGet package) is required by every plugin with a WebView UI
$WebView2Version = "1.0.3485.44"
$NuGetRoot = Join-Path $env:USERPROFILE "AppData\Local\PackageManagement\NuGet\Packages"
Write-Host "Checking WebView2 SDK package ... " -NoNewline
if (Get-ChildItem -Path $NuGetRoot -Filter "Microsoft.Web.WebView2*" -Directory -ErrorAction SilentlyContinue) {
    Write-Host "OK" -ForegroundColor Green
}
elseif ($InstallWebView2) {
    $dest = Join-Path $NuGetRoot "Microsoft.Web.WebView2.$WebView2Version"
    $zip = Join-Path $env:TEMP "Microsoft.Web.WebView2.$WebView2Version.zip"
    Invoke-WebRequest "https://www.nuget.org/api/v2/package/Microsoft.Web.WebView2/$WebView2Version" -OutFile $zip
    Expand-Archive $zip -DestinationPath $dest -Force
    Remove-Item $zip
    Write-Host "INSTALLED ($dest)" -ForegroundColor Green
}
else {
    Write-Host "NOT FOUND" -ForegroundColor Red
    throw "WebView2 NuGet package missing. Re-run with -InstallWebView2 to download it from nuget.org."
}

# ---- cmake cache generation -------------------------------------------------

if (-not $SkipCmakeGen) {
    Write-Header "Generating CMake cache (Visual Studio 17 2022)"

    $RepoRoot = Split-Path -Parent $PSScriptRoot
    $BuildPath = Join-Path $RepoRoot ($BuildDir.TrimStart(".\"))

    $cmakeArgs = @(
        "-S", $RepoRoot,
        "-B", $BuildPath,
        "-G", "Visual Studio 17 2022",
        "-A", "x64",
        "-DJUCE_PATH=$JucePath"
    )

    Write-Host "cmake $($cmakeArgs -join ' ')"
    & cmake @cmakeArgs
    if ($LASTEXITCODE -ne 0) {
        throw "CMake configuration failed (exit $LASTEXITCODE)."
    }

    Write-Host ""
    Write-Host "CMake cache generated at: $BuildPath" -ForegroundColor Green
}

# ---- summary ----------------------------------------------------------------

Write-Header "Environment OK"
Write-Host "  cmake  : $(& cmake --version | Select-Object -First 1)"
Write-Host "  git    : $(& git --version)"
Write-Host "  JUCE   : $JucePath"
if (-not $SkipCmakeGen) {
    Write-Host "  build  : $BuildDir"
}
Write-Host ""
Write-Host "Ready to build. Use 'cmake --build build --config Release' to compile." -ForegroundColor Cyan
