<#
.SYNOPSIS
    Packages a built plugin for Windows: an Inno Setup installer (.exe) plus a .zip.
.DESCRIPTION
    Takes the VST3 (and CLAP, if built) from build/plugins/<Plugin>/<Plugin>_artefacts/Release.
    The installer asks "all users" (admin, C:\Program Files\Common Files) or "only me"
    (no admin, %LOCALAPPDATA%\Programs\Common). Without Inno Setup only the .zip is made.
    Output: plugins/<Plugin>/dist/
.EXAMPLE
    pwsh -File scripts/package-windows.ps1 GainKnob -Version 1.0.0
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory)] [string] $PluginName,
    [string] $Version,
    [string] $BuildDir = (Join-Path (Split-Path -Parent $PSScriptRoot) 'build'),
    [string] $Publisher = 'PluginFreedom'
)
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$pluginDir = Join-Path $root "plugins/$PluginName"
if (-not (Test-Path $pluginDir)) { throw "Plugin not found: $pluginDir" }

$cmake = Get-Content -Raw (Join-Path $pluginDir 'CMakeLists.txt')
$product = if ($cmake -match 'PRODUCT_NAME\s+"([^"]+)"') { $Matches[1] } else { $PluginName }
if (-not $Version) {
    # Newest "## [x.y.z]" in the plugin CHANGELOG, else the juce_add_plugin VERSION, else 1.0.0
    $log = Join-Path $pluginDir 'CHANGELOG.md'
    $Version = if ((Test-Path $log) -and ((Get-Content -Raw $log) -match '##\s*\[?v?(\d+\.\d+\.\d+)')) { $Matches[1] }
               elseif ($cmake -match '\bVERSION\s+(\d+\.\d+\.\d+)') { $Matches[1] } else { '1.0.0' }
}

$art = Join-Path $BuildDir "plugins/$PluginName/${PluginName}_artefacts/Release"
$vst3 = Join-Path $art "VST3/$product.vst3"
$clap = Join-Path $art "CLAP/$product.clap"
if (-not (Test-Path $vst3)) { throw "VST3 not built: $vst3 (run scripts/build-and-install.ps1 $PluginName first)" }
$hasClap = Test-Path $clap

$dist = Join-Path $pluginDir 'dist'
$stage = Join-Path $dist 'stage'
Remove-Item -Recurse -Force $stage -ErrorAction SilentlyContinue
New-Item -ItemType Directory -Force $stage | Out-Null
Copy-Item -Recurse $vst3 $stage
if ($hasClap) { Copy-Item $clap $stage }
@"
$product $Version

Install: run the Setup .exe, or copy by hand:
  $product.vst3  ->  C:\Program Files\Common Files\VST3\   (or %LOCALAPPDATA%\Programs\Common\VST3\ without admin)
$(if ($hasClap) { "  $product.clap  ->  C:\Program Files\Common Files\CLAP\   (or %LOCALAPPDATA%\Programs\Common\CLAP\)" })
Then rescan plugins in your DAW. The plugin is unsigned; that is fine on Windows.
"@ | Set-Content (Join-Path $stage 'INSTALL.txt') -Encoding utf8

$zip = Join-Path $dist "$product-$Version-Windows.zip"
Compress-Archive -Path "$stage/*" -DestinationPath $zip -Force
Write-Host "Zip:       $zip"

$iscc = @("${env:ProgramFiles(x86)}\Inno Setup 6\ISCC.exe", "$env:ProgramFiles\Inno Setup 6\ISCC.exe", "$env:LOCALAPPDATA\Programs\Inno Setup 6\ISCC.exe") |
    Where-Object { Test-Path $_ } | Select-Object -First 1
if (-not $iscc) {
    Write-Warning 'Inno Setup 6 not found (winget install JRSoftware.InnoSetup): made the zip only.'
    Remove-Item -Recurse -Force $stage
    return
}

# Stable AppId per plugin so upgrades replace the old install
$md5 = [System.Security.Cryptography.MD5]::HashData([Text.Encoding]::UTF8.GetBytes("pfs/$PluginName"))
$appId = ([guid]::new($md5)).ToString().ToUpper()
$iss = Join-Path $dist "$product.iss"
@"
[Setup]
AppId={{$appId}
AppName=$product
AppVersion=$Version
AppPublisher=$Publisher
DefaultDirName={autopf}\$Publisher\$product
DisableDirPage=yes
DisableProgramGroupPage=yes
PrivilegesRequired=admin
PrivilegesRequiredOverridesAllowed=dialog commandline
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
OutputDir=$dist
OutputBaseFilename=$product-$Version-Windows-Setup
Compression=lzma2
SolidCompression=yes
WizardStyle=modern
UninstallDisplayName=$product $Version
InfoBeforeFile=$stage\INSTALL.txt

[Files]
Source: "$stage\$product.vst3\*"; DestDir: "{autocf}\VST3\$product.vst3"; Flags: recursesubdirs createallsubdirs ignoreversion
$(if ($hasClap) { "Source: `"$stage\$product.clap`"; DestDir: `"{autocf}\CLAP`"; Flags: ignoreversion" })
"@ | Set-Content $iss -Encoding utf8

& $iscc /Q $iss
if ($LASTEXITCODE -ne 0) { throw "ISCC failed ($LASTEXITCODE) on $iss" }
Remove-Item -Recurse -Force $stage
Write-Host "Installer: $(Join-Path $dist "$product-$Version-Windows-Setup.exe")"
