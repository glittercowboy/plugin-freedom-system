#Requires -Version 7
#Requires -PSEdition Core
<#
.SYNOPSIS
    Cross-platform bootstrapper for plugin-freedom-system.

.DESCRIPTION
    Detects the host platform, guides the user through plugin metadata prompts,
    validates or provisions core prerequisites, and prepares the repository for
    scaffolding a new JUCE plugin.

.PARAMETER PluginName
    Plugin name. If omitted, the wizard prompts for it interactively.

.PARAMETER CompanyName
    Company name embedded in the generated plugin metadata.

.PARAMETER PluginType
    Plugin kind: Effect or Instrument.

.PARAMETER DryRun
    Prints the actions without making changes.

.PARAMETER NonInteractive
    Fails instead of prompting when required metadata is missing.

.PARAMETER SkipSharing
    Skips automatic setup-sharing execution.
#>
param(
    [string]$PluginName,
    [string]$CompanyName,
    [ValidateSet('Effect', 'Instrument')]
    [string]$PluginType,
    [switch]$DryRun,
    [switch]$NonInteractive,
    [switch]$SkipSharing
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
$PSNativeCommandUseErrorActionPreference = $true

if (-not ($IsWindows -or $IsMacOS)) {
    throw 'scripts/install.ps1 supports Windows and macOS only.'
}

$script:RepositoryRoot = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
$script:WindowsAutomationModule = Join-Path $PSScriptRoot 'lib/windows-automation.psm1'
$script:SetupSharingScript = Join-Path $PSScriptRoot 'setup-sharing.ps1'
$script:VerifySharingScript = Join-Path $PSScriptRoot 'verify-multi-agent-sharing.ps1'
$script:JucePinnedVersion = '8.0.12'
$script:WebView2PackageVersion = '1.0.3485.44'
$script:MacHomebrewInstall = '$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)'

if ($IsWindows -and (Test-Path -LiteralPath $script:WindowsAutomationModule)) {
    Import-Module $script:WindowsAutomationModule -DisableNameChecking -Force
}

function Write-InstallerLine {
    param(
        [Parameter(Mandatory)]
        [string]$Message,

        [ValidateSet('INFO', 'OK', 'WARN', 'ERR', 'STEP')]
        [string]$Level = 'INFO'
    )

    $prefix = switch ($Level) {
        'OK' { '[OK]' }
        'WARN' { '[WARN]' }
        'ERR' { '[ERR]' }
        'STEP' { '==>' }
        default { '[INFO]' }
    }

    $color = switch ($Level) {
        'OK' { 'Green' }
        'WARN' { 'Yellow' }
        'ERR' { 'Red' }
        'STEP' { 'Cyan' }
        default { 'Gray' }
    }

    Write-Host "$prefix $Message" -ForegroundColor $color
}

function Test-Command {
    param(
        [Parameter(Mandatory)]
        [string]$Name
    )

    $command = Get-Command -Name $Name -ErrorAction SilentlyContinue | Select-Object -First 1
    [pscustomobject]@{
        Name = $Name
        Available = ($null -ne $command)
        Command = $command
        Path = if ($command) {
            if ($command.Path) {
                $command.Path
            } elseif ($command.Source) {
                $command.Source
            } else {
                $command.Definition
            }
        } else {
            $null
        }
    }
}

function Get-HostPlatform {
    if ($IsWindows) {
        return [pscustomobject]@{
            Name = 'Windows'
            DefaultJucePath = 'C:\SDKs\JUCE'
            ConfigurePreset = 'windows-vs2022'
            ConfigureBinaryDir = (Join-Path $script:RepositoryRoot 'build/windows-vs2022')
            HomePath = [System.Environment]::GetFolderPath('UserProfile')
            SharingMessage = 'Windows sharing uses Codex junctions, Copilot config updates, and Gemini probing.'
        }
    }

    [pscustomobject]@{
        Name = 'MacOS'
        DefaultJucePath = '/Applications/JUCE'
        ConfigurePreset = 'macos-default'
        ConfigureBinaryDir = (Join-Path $script:RepositoryRoot 'build/macos-xcode')
        HomePath = $HOME
        SharingMessage = 'macOS runs with an explicit sharing caveat because the current sharing script is Windows-oriented.'
    }
}

function Get-CurrentPwshPath {
    $pwsh = Test-Command -Name 'pwsh'
    if ($pwsh.Available -and $pwsh.Path) {
        return $pwsh.Path
    }

    $processPath = (Get-Process -Id $PID).Path
    if ($processPath) {
        return $processPath
    }

    throw 'Unable to resolve the current PowerShell executable path.'
}

function Read-WizardValue {
    param(
        [Parameter(Mandatory)]
        [string]$Prompt,

        [string]$DefaultValue
    )

    if ($NonInteractive) {
        if ([string]::IsNullOrWhiteSpace($DefaultValue)) {
            throw "Missing required value for '$Prompt' in -NonInteractive mode."
        }

        return $DefaultValue
    }

    $promptText = if ($DefaultValue) { "$Prompt [$DefaultValue]" } else { $Prompt }
    $value = Read-Host -Prompt $promptText
    if ([string]::IsNullOrWhiteSpace($value)) {
        return $DefaultValue
    }

    $value.Trim()
}

function Confirm-Choice {
    param(
        [Parameter(Mandatory)]
        [string]$Prompt,

        [bool]$DefaultYes = $true
    )

    if ($NonInteractive) {
        return $DefaultYes
    }

    $suffix = if ($DefaultYes) { '[Y/n]' } else { '[y/N]' }
    $response = Read-Host -Prompt "$Prompt $suffix"
    if ([string]::IsNullOrWhiteSpace($response)) {
        return $DefaultYes
    }

    switch ($response.Trim().ToLowerInvariant()) {
        'y' { return $true }
        'yes' { return $true }
        'n' { return $false }
        'no' { return $false }
        default { return $DefaultYes }
    }
}

function Invoke-NativeCommand {
    param(
        [Parameter(Mandatory)]
        [string]$FilePath,

        [string[]]$ArgumentList = @()
    )

    $display = @($FilePath) + $ArgumentList
    Write-InstallerLine -Level INFO -Message ('$ ' + ($display -join ' '))

    if ($DryRun) {
        return
    }

    & $FilePath @ArgumentList
}

function Request-Elevation {
    param(
        [Parameter(Mandatory)]
        [string]$Reason,

        [Parameter(Mandatory)]
        [string]$FilePath,

        [string[]]$ArgumentList = @()
    )

    if (-not (Confirm-Choice -Prompt "$Reason Continue with elevation?" -DefaultYes $true)) {
        throw "Elevation declined for: $Reason"
    }

    $display = @($FilePath) + $ArgumentList
    Write-InstallerLine -Level WARN -Message ('Elevation requested: ' + ($display -join ' '))

    if ($DryRun) {
        Write-InstallerLine -Level INFO -Message '[DryRun] Skipping elevated execution.'
        return
    }

    if ($IsWindows) {
        $process = Start-Process -FilePath $FilePath -ArgumentList $ArgumentList -Verb RunAs -Wait -PassThru
        if ($process.ExitCode -ne 0) {
            throw "Elevated command failed with exit code $($process.ExitCode)."
        }

        return
    }

    & sudo $FilePath @ArgumentList
}

function Invoke-IdempotentStep {
    param(
        [Parameter(Mandatory)]
        [string]$Name,

        [Parameter(Mandatory)]
        [scriptblock]$Test,

        [Parameter(Mandatory)]
        [scriptblock]$Action
    )

    Write-InstallerLine -Level STEP -Message $Name

    if (& $Test) {
        Write-InstallerLine -Level OK -Message "$Name already satisfied."
        return $true
    }

    try {
        & $Action

        if ($DryRun) {
            Write-InstallerLine -Level OK -Message "$Name simulated in dry run."
            return $true
        }

        if (& $Test) {
            Write-InstallerLine -Level OK -Message "$Name complete."
        } else {
            throw "$Name did not validate after execution."
        }

        return $true
    } catch {
        Write-InstallerLine -Level ERR -Message "$Name failed: $($_.Exception.Message)"
        if (Confirm-Choice -Prompt "Continue despite '$Name' failure?" -DefaultYes $false) {
            return $false
        }

        throw
    }
}

function Get-ToolVersionLine {
    param(
        [Parameter(Mandatory)]
        [string]$CommandName
    )

    if (-not (Test-Command -Name $CommandName).Available) {
        return 'not installed'
    }

    if ($DryRun) {
        return 'version lookup skipped in dry run'
    }

    try {
        (& $CommandName --version 2>&1 | Select-Object -First 1).ToString().Trim()
    } catch {
        'version unavailable'
    }
}

function Ensure-WindowsPackage {
    param(
        [Parameter(Mandatory)]
        [string]$PackageId,

        [string[]]$AdditionalArgs = @()
    )

    if (-not (Test-Command -Name 'winget').Available) {
        throw 'winget is required to provision Windows dependencies automatically.'
    }

    $args = @(
        'install',
        '--id', $PackageId,
        '-e',
        '--source', 'winget',
        '--accept-package-agreements',
        '--accept-source-agreements'
    ) + $AdditionalArgs

    Invoke-NativeCommand -FilePath 'winget' -ArgumentList $args
}

function Ensure-Homebrew {
    if ((Test-Command -Name 'brew').Available) {
        return
    }

    if (-not (Confirm-Choice -Prompt 'Homebrew is required on macOS to install Git and CMake. Install Homebrew now?' -DefaultYes $true)) {
        throw 'Homebrew is required for the macOS provisioning path.'
    }

    $bash = Test-Command -Name 'bash'
    if (-not $bash.Available) {
        throw 'bash is required to install Homebrew automatically.'
    }

    if (-not (Test-Command -Name 'curl').Available) {
        throw 'curl is required to install Homebrew automatically.'
    }

    if ($DryRun) {
        Write-InstallerLine -Level INFO -Message '[DryRun] Would install Homebrew using the official installer.'
        return
    }

    $env:NONINTERACTIVE = '1'
    Invoke-NativeCommand -FilePath $bash.Path -ArgumentList @('-c', $script:MacHomebrewInstall)
}

function Ensure-MacPackage {
    param(
        [Parameter(Mandatory)]
        [string]$PackageName
    )

    Ensure-Homebrew
    Invoke-NativeCommand -FilePath 'brew' -ArgumentList @('install', $PackageName)
}

function Test-BuildToolchainReady {
    if ($IsWindows) {
        $msbuildState = Get-ToolState -Name 'msbuild'
        return [bool]$msbuildState.Available
    }

    if (-not (Test-Command -Name 'xcode-select').Available) {
        return $false
    }

    if ($DryRun) {
        return $false
    }

    & xcode-select -p *> $null
    return ($LASTEXITCODE -eq 0)
}

function Ensure-BuildToolchain {
    if ($IsWindows) {
        Ensure-WindowsPackage -PackageId 'Microsoft.VisualStudio.Community' -AdditionalArgs @(
            '--override',
            '--add Microsoft.VisualStudio.Workload.NativeDesktop --includeRecommended --passive --wait'
        )
        return
    }

    if (-not (Confirm-Choice -Prompt 'Install or repair Xcode Command Line Tools now?' -DefaultYes $true)) {
        throw 'Xcode Command Line Tools or Xcode are required on macOS.'
    }

    Invoke-NativeCommand -FilePath 'xcode-select' -ArgumentList @('--install')
}

function Test-JuceInstall {
    param(
        [Parameter(Mandatory)]
        [string]$Path
    )

    Test-Path -LiteralPath $Path -PathType Container
}

function Test-PathNeedsElevation {
    param(
        [Parameter(Mandatory)]
        [string]$Path
    )

    if ($IsMacOS) {
        return $Path.StartsWith('/Applications', [System.StringComparison]::OrdinalIgnoreCase)
    }

    if ($IsWindows -and (Get-Command -Name 'Test-PathRequiresElevation' -ErrorAction SilentlyContinue)) {
        if (Test-PathRequiresElevation -Path $Path) {
            return $true
        }
    }

    if ($IsWindows) {
        $fullPath = [System.IO.Path]::GetFullPath($Path)
        $systemDriveRoot = [System.IO.Path]::GetFullPath((Join-Path $env:SystemDrive '\'))
        $userRoot = [System.IO.Path]::GetFullPath(([System.Environment]::GetFolderPath('UserProfile')))
        return $fullPath.StartsWith($systemDriveRoot, [System.StringComparison]::OrdinalIgnoreCase) -and
            (-not $fullPath.StartsWith($userRoot, [System.StringComparison]::OrdinalIgnoreCase))
    }

    return $false
}

function Install-JucePinned {
    param(
        [Parameter(Mandatory)]
        [string]$Destination
    )

    $parent = Split-Path -Parent $Destination
    $gitInfo = Test-Command -Name 'git'
    if (-not $gitInfo.Available) {
        throw 'Git is required before JUCE can be provisioned.'
    }

    $cloneArgs = @(
        'clone',
        '--branch', $script:JucePinnedVersion,
        '--depth', '1',
        'https://github.com/juce-framework/JUCE.git',
        $Destination
    )

    if ($DryRun) {
        Write-InstallerLine -Level INFO -Message "[DryRun] Would provision JUCE $($script:JucePinnedVersion) to $Destination."
        return
    }

    if ($parent -and -not (Test-Path -LiteralPath $parent)) {
        if (Test-PathNeedsElevation -Path $parent) {
            Request-Elevation -Reason "Create protected directory '$parent'" -FilePath (Get-CurrentPwshPath) -ArgumentList @(
                '-NoProfile',
                '-Command',
                "New-Item -ItemType Directory -Path '$parent' -Force | Out-Null"
            )
        } else {
            New-Item -ItemType Directory -Path $parent -Force | Out-Null
        }
    }

    if (Test-PathNeedsElevation -Path $Destination) {
        Request-Elevation -Reason "Install JUCE into '$Destination'" -FilePath $gitInfo.Path -ArgumentList $cloneArgs
        return
    }

    Invoke-NativeCommand -FilePath $gitInfo.Path -ArgumentList $cloneArgs
}

function Convert-ToIdentifier {
    param(
        [Parameter(Mandatory)]
        [string]$Value,

        [string]$Fallback = 'Plugin'
    )

    $normalized = ($Value -replace '[^A-Za-z0-9]', '')
    if ([string]::IsNullOrWhiteSpace($normalized)) {
        $normalized = $Fallback
    }

    if ($normalized[0] -match '\d') {
        $normalized = "$Fallback$normalized"
    }

    $normalized
}

function Convert-ToFourCharCode {
    param(
        [Parameter(Mandatory)]
        [string]$Value,

        [Parameter(Mandatory)]
        [string]$Fallback
    )

    $candidate = ($Value.ToUpperInvariant() -replace '[^A-Z0-9]', '')
    if ([string]::IsNullOrWhiteSpace($candidate)) {
        $candidate = $Fallback.ToUpperInvariant()
    }

    if ($candidate.Length -lt 4) {
        $candidate = $candidate.PadRight(4, 'X')
    }

    $candidate.Substring(0, 4)
}

function Write-Utf8File {
    param(
        [Parameter(Mandatory)]
        [string]$Path,

        [Parameter(Mandatory)]
        [string]$Content
    )

    if ($DryRun) {
        Write-InstallerLine -Level INFO -Message "[DryRun] Would write $Path"
        return
    }

    $parent = Split-Path -Parent $Path
    if ($parent -and -not (Test-Path -LiteralPath $parent)) {
        New-Item -ItemType Directory -Path $parent -Force | Out-Null
    }

    Set-Content -LiteralPath $Path -Value $Content -Encoding utf8NoBOM
}

function Get-WorkspaceInjectionSpecs {
    $specs = @()

    foreach ($directoryName in @('.claude', '.gemini')) {
        $sourcePath = Join-Path $script:RepositoryRoot $directoryName
        if (Test-Path -LiteralPath $sourcePath -PathType Container) {
            $specs += [pscustomobject]@{
                ItemType = 'Directory'
                Name = $directoryName
                SourcePath = $sourcePath
            }
        }
    }

    # NOTE: PLUGINS.md is intentionally excluded from injection specs.
    # The workspace-local PLUGINS.md is generated as an explicit manifest
    # (see New-WorkspacePluginsManifest / Sync-WorkspaceManifest) rather than
    # linked/hardlinked to the root registry, because a hardlink cannot track
    # folder rename semantics — the workspace manifest must document its own
    # sync path back to the canonical root PLUGINS.md.

    return $specs
}

function New-DirectoryWorkspaceLink {
    param(
        [Parameter(Mandatory)]
        [string]$LinkPath,

        [Parameter(Mandatory)]
        [string]$TargetPath
    )

    if ($DryRun) {
        Write-InstallerLine -Level INFO -Message "[DryRun] Would link $LinkPath -> $TargetPath"
        return
    }

    if ($IsWindows) {
        New-Item -ItemType Junction -Path $LinkPath -Target $TargetPath | Out-Null
        return
    }

    New-Item -ItemType SymbolicLink -Path $LinkPath -Target $TargetPath | Out-Null
}

function New-FileWorkspaceLink {
    param(
        [Parameter(Mandatory)]
        [string]$LinkPath,

        [Parameter(Mandatory)]
        [string]$TargetPath
    )

    if ($DryRun) {
        Write-InstallerLine -Level INFO -Message "[DryRun] Would link $LinkPath -> $TargetPath"
        return
    }

    if ($IsWindows) {
        New-Item -ItemType HardLink -Path $LinkPath -Target $TargetPath | Out-Null
        return
    }

    New-Item -ItemType SymbolicLink -Path $LinkPath -Target $TargetPath | Out-Null
}

function Test-WorkspaceLink {
    param(
        [Parameter(Mandatory)]
        [string]$LinkPath,

        [Parameter(Mandatory)]
        [string]$TargetPath,

        [Parameter(Mandatory)]
        [ValidateSet('Directory', 'File')]
        [string]$ItemType
    )

    if (-not (Test-Path -LiteralPath $LinkPath)) {
        return $false
    }

    try {
        $item = Get-Item -LiteralPath $LinkPath -Force -ErrorAction Stop
        $linkResolved = (Resolve-Path -LiteralPath $LinkPath -ErrorAction Stop).Path
        $targetResolved = (Resolve-Path -LiteralPath $TargetPath -ErrorAction Stop).Path

        if ($ItemType -eq 'Directory') {
            if (-not ($item.Attributes -band [System.IO.FileAttributes]::ReparsePoint)) {
                return $false
            }

            if ($item.Target) {
                $resolvedTarget = (Resolve-Path -LiteralPath $item.Target -ErrorAction Stop).Path
                return ($resolvedTarget -eq $targetResolved)
            }

            return ($linkResolved -eq $targetResolved)
        }

        if ($IsWindows) {
            $linkFile = Get-Item -LiteralPath $LinkPath -Force -ErrorAction Stop
            $targetFile = Get-Item -LiteralPath $TargetPath -Force -ErrorAction Stop
            return (
                ($linkResolved -eq $targetResolved) -and
                ($linkFile.LinkType -eq 'HardLink') -and
                ($linkFile.Length -eq $targetFile.Length)
            )
        }

        if (-not ($item.Attributes -band [System.IO.FileAttributes]::ReparsePoint)) {
            return $false
        }

        if ($item.Target) {
            $resolvedTarget = (Resolve-Path -LiteralPath $item.Target -ErrorAction Stop).Path
            return ($resolvedTarget -eq $targetResolved)
        }

        return ($linkResolved -eq $targetResolved)
    } catch {
        return $false
    }
}

function New-InjectedWorkspaceContext {
    param(
        [Parameter(Mandatory)]
        [pscustomobject]$Metadata
    )

    foreach ($spec in $Metadata.InjectedWorkspaceSpecs) {
        $linkPath = Join-Path $Metadata.PluginRoot $spec.Name
        if (Test-Path -LiteralPath $linkPath) {
            if (-not (Test-WorkspaceLink -LinkPath $linkPath -TargetPath $spec.SourcePath -ItemType $spec.ItemType)) {
                throw "Workspace injection path '$linkPath' already exists but is not linked to '$($spec.SourcePath)'."
            }

            continue
        }

        if ($spec.ItemType -eq 'Directory') {
            New-DirectoryWorkspaceLink -LinkPath $linkPath -TargetPath $spec.SourcePath
        } else {
            New-FileWorkspaceLink -LinkPath $linkPath -TargetPath $spec.SourcePath
        }
    }
}

# ---------------------------------------------------------------------------
# AUTONOMY CONTRACT — Workspace-local PLUGINS.md manifest
# ---------------------------------------------------------------------------
# The workspace-local PLUGINS.md is a generated manifest, NOT a link to the
# root registry.  Sync semantics:
#   - Root registry  : <repo-root>/PLUGINS.md  (canonical, all plugins)
#   - Workspace copy : plugins/<PluginName>/PLUGINS.md  (this file, local view)
#   - Refresh        : Re-run install.ps1 -PluginName <name> (idempotent), or
#                      call Sync-WorkspaceManifest directly.
#   - Rename/move    : Edit the Plugin Path column in BOTH files, then call
#                      Sync-WorkspaceManifest to regenerate the workspace copy.
# ---------------------------------------------------------------------------

function Get-WorkspacePluginsManifestContent {
    param(
        [Parameter(Mandatory)]
        [pscustomobject]$Metadata
    )

    $platform = if ($IsWindows) { 'windows' } else { 'macos' }
    $today    = Get-Date -Format 'yyyy-MM-dd'
    $relPath  = "./plugins/$($Metadata.PluginName)"

    @"
# Plugin Registry

<!-- AUTONOMY CONTRACT
     This workspace-local PLUGINS.md is generated by scripts/install.ps1.
     It tracks plugins local to this autonomous workspace only.

     Sync model
     ----------
     Root registry : <repo-root>/PLUGINS.md             (canonical, all plugins)
     Workspace copy: plugins/$($Metadata.PluginName)/PLUGINS.md  (this file, local view)

     Refresh       : pwsh -File <repo-root>\scripts\install.ps1 -PluginName $($Metadata.PluginName)
                     (idempotent — regenerates this file from current metadata)

     Rename/move   : If this plugin folder is renamed, update the Plugin Path
                     column in BOTH this file and the root PLUGINS.md, then run:
                       Sync-WorkspaceManifest -PluginRoot <new-path>
                     to regenerate the workspace copy with updated paths.

     Created       : $today
     Platform      : $platform
     Source        : scripts/install.ps1
-->

## State Legend

- **💡 Ideated** — Creative brief exists, no implementation
- **🚧 Stage N** — In development (specific stage number)
- **✅ Working** — Completed, not installed
- **📦 Installed** — Deployed to system folders

## Plugin Registry

| Plugin Name | Status | Version | Type | Plugin Path | Created | Platform |
|-------------|--------|---------|------|-------------|---------|----------|
| $($Metadata.ProductName) | 💡 Ideated | - | $($Metadata.PluginType) | $relPath | $today | $platform |

## Sync Instructions

To refresh this workspace manifest from the root registry:

    Copy-Item "<repo-root>\PLUGINS.md" -Destination ".\PLUGINS.md" -Force

Or regenerate via the installer (preserves all fields):

    pwsh -File "<repo-root>\scripts\install.ps1" -PluginName "$($Metadata.PluginName)"

After a rename/move, update the **Plugin Path** column above, then regenerate.
"@
}

function Sync-WorkspaceManifest {
    <#
    .SYNOPSIS
      Regenerates the workspace-local PLUGINS.md from current plugin metadata.
      Call this after any rename/move scenario to keep the manifest correct.
    #>
    param(
        [Parameter(Mandatory)]
        [string]$PluginRoot,

        [Parameter(Mandatory)]
        [pscustomobject]$Metadata
    )

    $manifestPath = Join-Path $PluginRoot 'PLUGINS.md'
    Write-InstallerLine -Level INFO -Message "Syncing workspace manifest: $manifestPath"
    Write-Utf8File -Path $manifestPath -Content (Get-WorkspacePluginsManifestContent -Metadata $Metadata)
    Write-InstallerLine -Level OK -Message "Workspace manifest refreshed: $manifestPath"
}

function Update-RootPluginsRegistry {
    <#
    .SYNOPSIS
      Adds the new plugin entry to the canonical root PLUGINS.md registry.
      Idempotent — skips if the plugin name already appears in the table.
    #>
    param(
        [Parameter(Mandatory)]
        [pscustomobject]$Metadata
    )

    $registryPath = Join-Path $script:RepositoryRoot 'PLUGINS.md'
    if (-not (Test-Path -LiteralPath $registryPath -PathType Leaf)) {
        Write-InstallerLine -Level WARN -Message "Root PLUGINS.md not found — skipping registry update"
        return
    }

    $content = Get-Content $registryPath -Raw -Encoding utf8
    $today   = Get-Date -Format 'yyyy-MM-dd'

    # Idempotent check — plugin name already in any table row
    if ($content -match ('(?m)^\|[^|]*' + [regex]::Escape($Metadata.ProductName) + '[^|]*\|')) {
        Write-InstallerLine -Level INFO -Message "Plugin already in root PLUGINS.md — skipping entry"
        return
    }

    $newRow = "| $($Metadata.ProductName) | 💡 Ideated | - | $($Metadata.PluginType) | $today |"

    # Insert immediately before the **For detailed** annotation line
    $lines       = $content -split "`n"
    $insertIndex = -1
    for ($i = 0; $i -lt $lines.Count; $i++) {
        if ($lines[$i] -match '^\*\*For detailed plugin') {
            $insertIndex = $i
            break
        }
    }

    if ($insertIndex -ge 0) {
        $newLines = $lines[0..($insertIndex - 1)] + @($newRow) + $lines[$insertIndex..($lines.Count - 1)]
        $updated  = $newLines -join "`n"
    } else {
        # Fallback: append to end of file
        $updated = $content.TrimEnd() + "`n$newRow`n"
    }

    if ($DryRun) {
        Write-InstallerLine -Level INFO -Message "[DryRun] Would add '$($Metadata.ProductName)' to root PLUGINS.md"
        return
    }

    Set-Content -LiteralPath $registryPath -Value $updated -Encoding utf8NoBOM
    Write-InstallerLine -Level OK -Message "Added '$($Metadata.ProductName)' to root PLUGINS.md"
}

# ---------------------------------------------------------------------------
# COPILOT CLI — Skill directory registration
# ---------------------------------------------------------------------------
# Ensures the plugin's .claude/skills directory (injected as a junction) is
# listed in ~/.copilot/config.json skillDirectories so that GitHub Copilot CLI
# can discover and surface project-level skills when working inside the plugin
# workspace.  Also registers the plugin root in trusted_folders.
# ---------------------------------------------------------------------------

function Register-CopilotSkillDirectory {
    <#
    .SYNOPSIS
      Registers the plugin's skill directory in the Copilot CLI config.
      Idempotent — no-ops if the paths are already present.
    #>
    param(
        [Parameter(Mandatory)]
        [pscustomobject]$Metadata
    )

    $copilotConfigPath = Join-Path $HOME '.copilot' 'config.json'

    if (-not (Test-Path -LiteralPath $copilotConfigPath -PathType Leaf)) {
        Write-InstallerLine -Level WARN -Message "Copilot config not found at $copilotConfigPath — skipping skill registration."
        return
    }

    $pluginSkillsPath = Join-Path $Metadata.PluginRoot '.claude' 'skills'
    $pluginRoot = $Metadata.PluginRoot

    if ($DryRun) {
        Write-InstallerLine -Level INFO -Message "[DryRun] Would register skill dir: $pluginSkillsPath"
        Write-InstallerLine -Level INFO -Message "[DryRun] Would trust folder: $pluginRoot"
        return
    }

    $raw    = Get-Content -LiteralPath $copilotConfigPath -Raw -Encoding utf8
    $config = $raw | ConvertFrom-Json

    # Ensure skillDirectories property exists
    if (-not ($config.PSObject.Properties.Name -contains 'skillDirectories')) {
        $config | Add-Member -MemberType NoteProperty -Name 'skillDirectories' -Value @()
    }

    # Ensure trusted_folders property exists
    if (-not ($config.PSObject.Properties.Name -contains 'trusted_folders')) {
        $config | Add-Member -MemberType NoteProperty -Name 'trusted_folders' -Value @()
    }

    $skillDirs     = [System.Collections.Generic.List[string]]($config.skillDirectories)
    $trustedFolders = [System.Collections.Generic.List[string]]($config.trusted_folders)

    $addedSkills  = $false
    $addedTrusted = $false

    if (-not $skillDirs.Contains($pluginSkillsPath)) {
        $skillDirs.Add($pluginSkillsPath)
        $addedSkills = $true
    }

    if (-not $trustedFolders.Contains($pluginRoot)) {
        $trustedFolders.Add($pluginRoot)
        $addedTrusted = $true
    }

    if (-not $addedSkills -and -not $addedTrusted) {
        Write-InstallerLine -Level INFO -Message "Copilot skill directory already registered."
        return
    }

    $config.skillDirectories = $skillDirs.ToArray()
    $config.trusted_folders  = $trustedFolders.ToArray()

    $config | ConvertTo-Json -Depth 10 | Set-Content -LiteralPath $copilotConfigPath -Encoding utf8NoBOM

    if ($addedSkills) {
        Write-InstallerLine -Level OK -Message "Registered Copilot skill directory: $pluginSkillsPath"
    }
    if ($addedTrusted) {
        Write-InstallerLine -Level OK -Message "Added Copilot trusted folder: $pluginRoot"
    }
}

function Test-CopilotSkillDirectoryRegistered {
    param(
        [Parameter(Mandatory)]
        [pscustomobject]$Metadata
    )

    $copilotConfigPath = Join-Path $HOME '.copilot' 'config.json'
    if (-not (Test-Path -LiteralPath $copilotConfigPath -PathType Leaf)) {
        return $true  # No config — treat as already done (non-fatal)
    }

    $pluginSkillsPath = Join-Path $Metadata.PluginRoot '.claude' 'skills'
    $config = Get-Content -LiteralPath $copilotConfigPath -Raw | ConvertFrom-Json

    if (-not ($config.PSObject.Properties.Name -contains 'skillDirectories')) {
        return $false
    }

    return $config.skillDirectories -contains $pluginSkillsPath
}

# ---------------------------------------------------------------------------
# GEMINI CLI — Project and trust registration
# ---------------------------------------------------------------------------
# Ensures the plugin directory is registered in ~/.gemini/projects.json and
# ~/.gemini/trustedFolders.json.  Gemini auto-discovers skills from the
# .gemini/skills/ directory (injected as a junction) when the project is
# known and trusted.
# ---------------------------------------------------------------------------

function Register-GeminiProject {
    <#
    .SYNOPSIS
      Registers the plugin in the Gemini CLI project registry and trust store.
      Idempotent — no-ops if entries are already present.
    #>
    param(
        [Parameter(Mandatory)]
        [pscustomobject]$Metadata
    )

    $geminiDir = Join-Path $HOME '.gemini'

    if (-not (Test-Path -LiteralPath $geminiDir -PathType Container)) {
        Write-InstallerLine -Level WARN -Message "Gemini config directory not found at $geminiDir — skipping."
        return
    }

    if ($DryRun) {
        Write-InstallerLine -Level INFO -Message "[DryRun] Would register Gemini project: $($Metadata.PluginRoot)"
        return
    }

    $pluginRoot  = $Metadata.PluginRoot
    # Gemini keys are stored lowercase
    $projectKey  = $pluginRoot.ToLowerInvariant()
    $projectName = $Metadata.PluginName.ToLowerInvariant()

    # --- projects.json ---
    $projectsPath = Join-Path $geminiDir 'projects.json'
    if (Test-Path -LiteralPath $projectsPath -PathType Leaf) {
        $projects = Get-Content -LiteralPath $projectsPath -Raw | ConvertFrom-Json
        if (-not $projects.projects.PSObject.Properties[$projectKey]) {
            $projects.projects | Add-Member -MemberType NoteProperty -Name $projectKey -Value $projectName
            $projects | ConvertTo-Json -Depth 10 | Set-Content -LiteralPath $projectsPath -Encoding utf8NoBOM
            Write-InstallerLine -Level OK -Message "Registered Gemini project: $pluginRoot"
        } else {
            Write-InstallerLine -Level INFO -Message "Gemini project already registered."
        }
    }

    # --- trustedFolders.json ---
    $trustedPath = Join-Path $geminiDir 'trustedFolders.json'
    if (Test-Path -LiteralPath $trustedPath -PathType Leaf) {
        $trusted = Get-Content -LiteralPath $trustedPath -Raw | ConvertFrom-Json
        if (-not $trusted.PSObject.Properties[$pluginRoot]) {
            $trusted | Add-Member -MemberType NoteProperty -Name $pluginRoot -Value 'TRUST_FOLDER'
            $trusted | ConvertTo-Json -Depth 10 | Set-Content -LiteralPath $trustedPath -Encoding utf8NoBOM
            Write-InstallerLine -Level OK -Message "Added Gemini trusted folder: $pluginRoot"
        } else {
            Write-InstallerLine -Level INFO -Message "Gemini trusted folder already registered."
        }
    }
}

function Test-GeminiProjectRegistered {
    param(
        [Parameter(Mandatory)]
        [pscustomobject]$Metadata
    )

    $projectsPath = Join-Path $HOME '.gemini' 'projects.json'
    if (-not (Test-Path -LiteralPath $projectsPath -PathType Leaf)) {
        return $true  # No config — treat as already done (non-fatal)
    }

    $projectKey = $Metadata.PluginRoot.ToLowerInvariant()
    $projects   = Get-Content -LiteralPath $projectsPath -Raw | ConvertFrom-Json
    return [bool]$projects.projects.PSObject.Properties[$projectKey]
}

# ---------------------------------------------------------------------------
# CODEX CLI — Trusted project registration
# ---------------------------------------------------------------------------
# Adds the plugin directory to the [projects] section of ~/.codex/config.toml
# so Codex CLI grants it trust_level = "trusted" when working inside the
# plugin workspace.
# ---------------------------------------------------------------------------

function Register-CodexTrustedProject {
    <#
    .SYNOPSIS
      Adds the plugin to the Codex CLI trusted projects list in config.toml.
      Idempotent — no-ops if the entry is already present.
    #>
    param(
        [Parameter(Mandatory)]
        [pscustomobject]$Metadata
    )

    $codexConfigPath = Join-Path $HOME '.codex' 'config.toml'

    if (-not (Test-Path -LiteralPath $codexConfigPath -PathType Leaf)) {
        Write-InstallerLine -Level WARN -Message "Codex config not found at $codexConfigPath — skipping."
        return
    }

    $pluginRoot = $Metadata.PluginRoot

    if ($DryRun) {
        Write-InstallerLine -Level INFO -Message "[DryRun] Would trust Codex project: $pluginRoot"
        return
    }

    $content = Get-Content -LiteralPath $codexConfigPath -Raw

    # Check if any variant of the path is already present
    if ($content -match [regex]::Escape($pluginRoot)) {
        Write-InstallerLine -Level INFO -Message "Codex trusted project already registered."
        return
    }

    $entry = "`n[projects.'$pluginRoot']`ntrust_level = `"trusted`""
    Add-Content -LiteralPath $codexConfigPath -Value $entry -Encoding utf8NoBOM
    Write-InstallerLine -Level OK -Message "Registered Codex trusted project: $pluginRoot"
}

function Test-CodexTrustedProjectRegistered {
    param(
        [Parameter(Mandatory)]
        [pscustomobject]$Metadata
    )

    $codexConfigPath = Join-Path $HOME '.codex' 'config.toml'
    if (-not (Test-Path -LiteralPath $codexConfigPath -PathType Leaf)) {
        return $true  # No config — treat as already done (non-fatal)
    }

    $content = Get-Content -LiteralPath $codexConfigPath -Raw
    return $content -match [regex]::Escape($Metadata.PluginRoot)
}

# ---------------------------------------------------------------------------
# AUTONOMY CONTRACT — Isolated workspace build entrypoint
# ---------------------------------------------------------------------------
# Each scaffolded plugin workspace ships a workspace-build/ subdirectory that
# contains a self-contained CMakeLists.txt and CMakePresets.json.  This makes
# the plugin buildable outside the root repository tree:
#
#   Stage workspace to a temp directory, then:
#     cd workspace-build
#     cmake --preset windows-standalone
#     cmake --build build/windows --config Release
#
# The wrapper discovers JUCE at the same platform-default paths used by the
# root project, so the same SDK installation serves both build contexts.
# ---------------------------------------------------------------------------

function Get-StandaloneWorkspaceCMakeTemplate {
    param(
        [Parameter(Mandatory)]
        [pscustomobject]$Metadata
    )

    @"
cmake_minimum_required(VERSION 3.22)

# Isolated workspace build entry point — generated by scripts/install.ps1
# This wrapper lets the plugin workspace be staged and configured outside
# the main repository tree without depending on the root CMakeLists.txt.
#
# Usage (from this directory — workspace-build/):
#   cmake --preset windows-standalone  # Windows VS 2022
#   cmake --preset macos-standalone    # macOS Xcode
#
# Or without presets (any platform):
#   cmake -S . -B build -DJUCE_PATH=<path-to-juce>

project($($Metadata.TargetName)StandaloneWorkspace VERSION 1.0.0)

# --- JUCE path (mirrors root CMakeLists.txt platform defaults) ---
if(WIN32)
    set(JUCE_PATH "C:/SDKs/JUCE" CACHE PATH "Path to JUCE framework")
else()
    set(JUCE_PATH "/Applications/JUCE" CACHE PATH "Path to JUCE framework")
endif()

if(NOT EXISTS "`${JUCE_PATH}")
    message(FATAL_ERROR
        "JUCE not found at '`${JUCE_PATH}'. "
        "Set -DJUCE_PATH=<path> to override."
    )
endif()

# Add JUCE — same discovery used by the root project
add_subdirectory(`${JUCE_PATH} JUCE)

# Include the plugin — parent of this workspace-build/ directory
add_subdirectory(.. $($Metadata.TargetName))
"@
}

function Get-WorkspaceBuildPresetsTemplate {
    # Returns a CMakePresets.json string for use inside workspace-build/.
    # Preset names intentionally differ from root presets to avoid collision
    # when this directory is opened alongside the root project.
    @"
{
  "version": 3,
  "cmakeMinimumRequired": { "major": 3, "minor": 22, "patch": 0 },
  "configurePresets": [
    {
      "name": "windows-standalone",
      "displayName": "Windows VS2022 — Isolated Workspace",
      "generator": "Visual Studio 17 2022",
      "architecture": "x64",
      "binaryDir": "`${sourceDir}/build/windows",
      "condition": {
        "type": "equals",
        "lhs": "`${hostSystemName}",
        "rhs": "Windows"
      },
      "cacheVariables": {
        "JUCE_PATH": "C:/SDKs/JUCE",
        "CMAKE_CONFIGURATION_TYPES": "Release",
        "JUCE_WEBVIEW2_PACKAGE_LOCATION": "`$env{LOCALAPPDATA}/PackageManagement/NuGet/Packages"
      }
    },
    {
      "name": "macos-standalone",
      "displayName": "macOS Xcode — Isolated Workspace",
      "generator": "Xcode",
      "binaryDir": "`${sourceDir}/build/macos",
      "condition": {
        "type": "equals",
        "lhs": "`${hostSystemName}",
        "rhs": "Darwin"
      },
      "cacheVariables": {
        "JUCE_PATH": "/Applications/JUCE"
      }
    }
  ]
}
"@
}

function New-IsolatedWorkspaceBuildEntrypoint {
    <#
    .SYNOPSIS
      Creates workspace-build/ inside the plugin directory with a standalone
      CMakeLists.txt and CMakePresets.json that configure and build the plugin
      without the root repository tree.
    #>
    param(
        [Parameter(Mandatory)]
        [pscustomobject]$Metadata
    )

    $workspaceBuildDir = Join-Path $Metadata.PluginRoot 'workspace-build'
    $cmakePath         = Join-Path $workspaceBuildDir 'CMakeLists.txt'
    $presetsPath       = Join-Path $workspaceBuildDir 'CMakePresets.json'

    if (-not $DryRun -and -not (Test-Path -LiteralPath $workspaceBuildDir)) {
        New-Item -ItemType Directory -Path $workspaceBuildDir -Force | Out-Null
    }

    Write-Utf8File -Path $cmakePath   -Content (Get-StandaloneWorkspaceCMakeTemplate -Metadata $Metadata)
    Write-Utf8File -Path $presetsPath -Content (Get-WorkspaceBuildPresetsTemplate)
    Write-InstallerLine -Level OK -Message "Isolated build entrypoint: $workspaceBuildDir"
}

function Test-PluginScaffold {
    param(
        [Parameter(Mandatory)]
        [pscustomobject]$Metadata
    )

    $requiredFiles = @(
        (Join-Path $Metadata.PluginRoot 'CMakeLists.txt'),
        (Join-Path $Metadata.SourceRoot 'PluginProcessor.h'),
        (Join-Path $Metadata.SourceRoot 'PluginProcessor.cpp'),
        (Join-Path $Metadata.SourceRoot 'PluginEditor.h'),
        (Join-Path $Metadata.SourceRoot 'PluginEditor.cpp'),
        # Autonomy contract artifacts
        (Join-Path $Metadata.PluginRoot 'PLUGINS.md'),
        (Join-Path $Metadata.PluginRoot 'workspace-build\CMakeLists.txt')
    )

    foreach ($file in $requiredFiles) {
        if (-not (Test-Path -LiteralPath $file -PathType Leaf)) {
            return $false
        }
    }

    foreach ($spec in $Metadata.InjectedWorkspaceSpecs) {
        $linkPath = Join-Path $Metadata.PluginRoot $spec.Name
        if (-not (Test-WorkspaceLink -LinkPath $linkPath -TargetPath $spec.SourcePath -ItemType $spec.ItemType)) {
            return $false
        }
    }

    return $true
}

function Get-PluginCMakeTemplate {
    param(
        [Parameter(Mandatory)]
        [pscustomobject]$Metadata
    )

    @"
cmake_minimum_required(VERSION 3.15)

# Plugin formats: AU is macOS-only; VST3 and Standalone are cross-platform
if(WIN32)
    set($($Metadata.FormatsVariable) VST3 Standalone)
else()
    set($($Metadata.FormatsVariable) VST3 AU Standalone)
endif()

juce_add_plugin($($Metadata.TargetName)
    COMPANY_NAME "$($Metadata.CompanyName)"
    PLUGIN_MANUFACTURER_CODE $($Metadata.ManufacturerCode)
    PLUGIN_CODE $($Metadata.PluginCode)
    FORMATS `${$($Metadata.FormatsVariable)}
    IS_SYNTH $($Metadata.IsSynthLiteral)
    NEEDS_MIDI_INPUT $($Metadata.NeedsMidiInputLiteral)
    NEEDS_MIDI_OUTPUT FALSE
    PRODUCT_NAME "$($Metadata.ProductName)"
)

target_sources($($Metadata.TargetName)
    PRIVATE
        Source/PluginProcessor.cpp
        Source/PluginEditor.cpp
)

target_include_directories($($Metadata.TargetName)
    PRIVATE
        Source
)

target_link_libraries($($Metadata.TargetName)
    PRIVATE
        juce::juce_audio_basics
        juce::juce_audio_devices
        juce::juce_audio_formats
        juce::juce_audio_plugin_client
        juce::juce_audio_processors
        juce::juce_audio_utils
        juce::juce_core
        juce::juce_data_structures
        juce::juce_events
        juce::juce_graphics
        juce::juce_gui_basics
    PUBLIC
        juce::juce_recommended_config_flags
        juce::juce_recommended_lto_flags
        juce::juce_recommended_warning_flags
)

juce_generate_juce_header($($Metadata.TargetName))

target_compile_definitions($($Metadata.TargetName)
    PUBLIC
        JUCE_VST3_CAN_REPLACE_VST2=0
)
"@
}

function Get-PluginProcessorHeaderTemplate {
    param(
        [Parameter(Mandatory)]
        [pscustomobject]$Metadata
    )

    @"
#pragma once

#include <JuceHeader.h>

class $($Metadata.ClassName)AudioProcessor final : public juce::AudioProcessor
{
public:
    $($Metadata.ClassName)AudioProcessor();
    ~$($Metadata.ClassName)AudioProcessor() override = default;

    void prepareToPlay(double sampleRate, int samplesPerBlock) override;
    void releaseResources() override;

#if !JucePlugin_IsMidiEffect
    bool isBusesLayoutSupported(const BusesLayout& layouts) const override;
#endif

    void processBlock(juce::AudioBuffer<float>&, juce::MidiBuffer&) override;

    juce::AudioProcessorEditor* createEditor() override;
    bool hasEditor() const override;

    const juce::String getName() const override;

    bool acceptsMidi() const override;
    bool producesMidi() const override;
    bool isMidiEffect() const override;
    double getTailLengthSeconds() const override;

    int getNumPrograms() override;
    int getCurrentProgram() override;
    void setCurrentProgram(int index) override;
    const juce::String getProgramName(int index) override;
    void changeProgramName(int index, const juce::String& newName) override;

    void getStateInformation(juce::MemoryBlock& destData) override;
    void setStateInformation(const void* data, int sizeInBytes) override;

private:
    JUCE_DECLARE_NON_COPYABLE_WITH_LEAK_DETECTOR($($Metadata.ClassName)AudioProcessor)
};
"@
}

function Get-PluginProcessorSourceTemplate {
    param(
        [Parameter(Mandatory)]
        [pscustomobject]$Metadata
    )

    $busLayout = if ($Metadata.PluginType -eq 'Instrument') {
@"
#if !JucePlugin_IsMidiEffect
    BusesProperties()
        .withOutput("Output", juce::AudioChannelSet::stereo(), true)
#endif
"@
    } else {
@"
#if !JucePlugin_IsMidiEffect
    BusesProperties()
        .withInput("Input", juce::AudioChannelSet::stereo(), true)
        .withOutput("Output", juce::AudioChannelSet::stereo(), true)
#endif
"@
    }

    $layoutCheck = if ($Metadata.PluginType -eq 'Instrument') {
@"
    const auto output = layouts.getMainOutputChannelSet();
    return output == juce::AudioChannelSet::mono() || output == juce::AudioChannelSet::stereo();
"@
    } else {
@"
    const auto output = layouts.getMainOutputChannelSet();
    if (output != juce::AudioChannelSet::mono() && output != juce::AudioChannelSet::stereo())
        return false;

    return output == layouts.getMainInputChannelSet();
"@
    }

    @"
#include "PluginProcessor.h"
#include "PluginEditor.h"

$($Metadata.ClassName)AudioProcessor::$($Metadata.ClassName)AudioProcessor()
    : juce::AudioProcessor(
$busLayout
    )
{
}

void $($Metadata.ClassName)AudioProcessor::prepareToPlay(double sampleRate, int samplesPerBlock)
{
    juce::ignoreUnused(sampleRate, samplesPerBlock);
}

void $($Metadata.ClassName)AudioProcessor::releaseResources()
{
}

#if !JucePlugin_IsMidiEffect
bool $($Metadata.ClassName)AudioProcessor::isBusesLayoutSupported(const BusesLayout& layouts) const
{
$layoutCheck
}
#endif

void $($Metadata.ClassName)AudioProcessor::processBlock(juce::AudioBuffer<float>& buffer, juce::MidiBuffer& midiMessages)
{
    juce::ScopedNoDenormals noDenormals;
    juce::ignoreUnused(midiMessages);

    for (auto channel = getTotalNumInputChannels(); channel < getTotalNumOutputChannels(); ++channel)
        buffer.clear(channel, 0, buffer.getNumSamples());
}

juce::AudioProcessorEditor* $($Metadata.ClassName)AudioProcessor::createEditor()
{
    return new $($Metadata.ClassName)AudioProcessorEditor(*this);
}

bool $($Metadata.ClassName)AudioProcessor::hasEditor() const
{
    return true;
}

const juce::String $($Metadata.ClassName)AudioProcessor::getName() const
{
    return JucePlugin_Name;
}

bool $($Metadata.ClassName)AudioProcessor::acceptsMidi() const
{
    return $($Metadata.AcceptsMidiLiteral);
}

bool $($Metadata.ClassName)AudioProcessor::producesMidi() const
{
    return false;
}

bool $($Metadata.ClassName)AudioProcessor::isMidiEffect() const
{
    return false;
}

double $($Metadata.ClassName)AudioProcessor::getTailLengthSeconds() const
{
    return 0.0;
}

int $($Metadata.ClassName)AudioProcessor::getNumPrograms()
{
    return 1;
}

int $($Metadata.ClassName)AudioProcessor::getCurrentProgram()
{
    return 0;
}

void $($Metadata.ClassName)AudioProcessor::setCurrentProgram(int index)
{
    juce::ignoreUnused(index);
}

const juce::String $($Metadata.ClassName)AudioProcessor::getProgramName(int index)
{
    juce::ignoreUnused(index);
    return {};
}

void $($Metadata.ClassName)AudioProcessor::changeProgramName(int index, const juce::String& newName)
{
    juce::ignoreUnused(index, newName);
}

void $($Metadata.ClassName)AudioProcessor::getStateInformation(juce::MemoryBlock& destData)
{
    juce::ignoreUnused(destData);
}

void $($Metadata.ClassName)AudioProcessor::setStateInformation(const void* data, int sizeInBytes)
{
    juce::ignoreUnused(data, sizeInBytes);
}
"@
}

function Get-PluginEditorHeaderTemplate {
    param(
        [Parameter(Mandatory)]
        [pscustomobject]$Metadata
    )

    @"
#pragma once

#include <JuceHeader.h>
#include "PluginProcessor.h"

class $($Metadata.ClassName)AudioProcessorEditor final : public juce::AudioProcessorEditor
{
public:
    explicit $($Metadata.ClassName)AudioProcessorEditor($($Metadata.ClassName)AudioProcessor&);
    ~$($Metadata.ClassName)AudioProcessorEditor() override = default;

    void paint(juce::Graphics&) override;
    void resized() override;

private:
    $($Metadata.ClassName)AudioProcessor& processor;

    JUCE_DECLARE_NON_COPYABLE_WITH_LEAK_DETECTOR($($Metadata.ClassName)AudioProcessorEditor)
};
"@
}

function Get-PluginEditorSourceTemplate {
    param(
        [Parameter(Mandatory)]
        [pscustomobject]$Metadata
    )

    @"
#include "PluginEditor.h"

$($Metadata.ClassName)AudioProcessorEditor::$($Metadata.ClassName)AudioProcessorEditor($($Metadata.ClassName)AudioProcessor& processorToEdit)
    : juce::AudioProcessorEditor(&processorToEdit),
      processor(processorToEdit)
{
    setSize(420, 180);
}

void $($Metadata.ClassName)AudioProcessorEditor::paint(juce::Graphics& g)
{
    juce::ignoreUnused(processor);

    g.fillAll(juce::Colours::black);
    g.setColour(juce::Colours::white);
    g.setFont(juce::FontOptions(28.0f));
    g.drawFittedText("$($Metadata.ProductName)", getLocalBounds().removeFromTop(92), juce::Justification::centred, 1);
    g.setFont(juce::FontOptions(15.0f));
    g.drawFittedText("$($Metadata.PluginType) scaffold generated by scripts/install.ps1", getLocalBounds().reduced(20), juce::Justification::centredBottom, 2);
}

void $($Metadata.ClassName)AudioProcessorEditor::resized()
{
}
"@
}

function New-PluginScaffold {
    param(
        [Parameter(Mandatory)]
        [pscustomobject]$Metadata
    )

    if ((Test-Path -LiteralPath $Metadata.PluginRoot) -and (-not (Test-PluginScaffold -Metadata $Metadata))) {
        throw "Plugin directory '$($Metadata.PluginRoot)' already exists but does not match the expected scaffold."
    }

    if ($DryRun) {
        Write-InstallerLine -Level INFO -Message "[DryRun] Would scaffold $($Metadata.PluginRoot)"
    } else {
        New-Item -ItemType Directory -Path $Metadata.SourceRoot -Force | Out-Null
    }

    New-InjectedWorkspaceContext -Metadata $Metadata
    Write-Utf8File -Path (Join-Path $Metadata.PluginRoot 'CMakeLists.txt') -Content (Get-PluginCMakeTemplate -Metadata $Metadata)
    Write-Utf8File -Path (Join-Path $Metadata.SourceRoot 'PluginProcessor.h') -Content (Get-PluginProcessorHeaderTemplate -Metadata $Metadata)
    Write-Utf8File -Path (Join-Path $Metadata.SourceRoot 'PluginProcessor.cpp') -Content (Get-PluginProcessorSourceTemplate -Metadata $Metadata)
    Write-Utf8File -Path (Join-Path $Metadata.SourceRoot 'PluginEditor.h') -Content (Get-PluginEditorHeaderTemplate -Metadata $Metadata)
    Write-Utf8File -Path (Join-Path $Metadata.SourceRoot 'PluginEditor.cpp') -Content (Get-PluginEditorSourceTemplate -Metadata $Metadata)

    # Autonomy contract — workspace manifest (explicit, not a hardlink)
    Sync-WorkspaceManifest -PluginRoot $Metadata.PluginRoot -Metadata $Metadata

    # Autonomy contract — isolated build entrypoint for out-of-repo staging
    New-IsolatedWorkspaceBuildEntrypoint -Metadata $Metadata

    # Update the canonical root registry so it stays synchronized
    Update-RootPluginsRegistry -Metadata $Metadata
}

function Invoke-CMakePresetValidation {
    param(
        [Parameter(Mandatory)]
        [pscustomobject]$Platform
    )

    if (-not (Test-Path -LiteralPath (Join-Path $script:RepositoryRoot 'CMakePresets.json'))) {
        throw 'CMakePresets.json is required before validation can run.'
    }

    Invoke-NativeCommand -FilePath 'cmake' -ArgumentList @('--preset', $Platform.ConfigurePreset)
}

function Test-CMakePresetValidationReady {
    param(
        [Parameter(Mandatory)]
        [pscustomobject]$Platform
    )

    if ([string]::IsNullOrWhiteSpace($Platform.ConfigureBinaryDir)) {
        return $false
    }

    return (Test-Path -LiteralPath (Join-Path $Platform.ConfigureBinaryDir 'CMakeCache.txt') -PathType Leaf)
}

function Test-MultiAgentSharingReady {
    if ($IsMacOS) {
        # setup-sharing.ps1 intentionally exits early on macOS with a limitation notice.
        return $true
    }

    if (-not (Test-Path -LiteralPath $script:VerifySharingScript -PathType Leaf)) {
        return $false
    }

    if ($DryRun) {
        return $false
    }

    try {
        $verifyArgs = @(
            '-NoProfile',
            '-File', $script:VerifySharingScript,
            '-ProjectRoot', $script:RepositoryRoot,
            '-UserHome', (Get-HostPlatform).HomePath
        )

        & (Get-CurrentPwshPath) @verifyArgs *> $null
        return ($LASTEXITCODE -eq 0)
    } catch {
        return $false
    }
}

function Test-ProjectRequiresWindowsWebView2 {
    if (-not $IsWindows) {
        return $false
    }

    $pluginRoot = Join-Path $script:RepositoryRoot 'plugins'
    if (-not (Test-Path -LiteralPath $pluginRoot -PathType Container)) {
        return $false
    }

    $pluginCMakeFiles = Get-ChildItem -Path $pluginRoot -Filter 'CMakeLists.txt' -Recurse -File -ErrorAction SilentlyContinue
    foreach ($file in $pluginCMakeFiles) {
        if (Select-String -Path $file.FullName -Pattern 'NEEDS_WEBVIEW2\s+TRUE' -Quiet) {
            return $true
        }
    }

    return $false
}

function Get-WebView2PackageRoot {
    $packageRoot = Join-Path $env:USERPROFILE 'AppData\Local\PackageManagement\NuGet\Packages'
    if (-not (Test-Path -LiteralPath $packageRoot -PathType Container)) {
        return $null
    }

    $matches = Get-ChildItem -Path $packageRoot -Directory -Filter '*Microsoft.Web.WebView2*' -ErrorAction SilentlyContinue
    foreach ($match in $matches) {
        $headerPath = Join-Path $match.FullName 'build\native\include\WebView2.h'
        $libraryPath = Join-Path $match.FullName 'build\native\x64\WebView2LoaderStatic.lib'
        if ((Test-Path -LiteralPath $headerPath -PathType Leaf) -and (Test-Path -LiteralPath $libraryPath -PathType Leaf)) {
            return $match.FullName
        }
    }

    return $null
}

function Install-WebView2Package {
    $pwshPath = Get-CurrentPwshPath
    $registerSourceCommand = @'
if (-not (Get-PackageSource -Name nugetRepository -ErrorAction SilentlyContinue)) {
    Register-PackageSource -ProviderName NuGet -Name nugetRepository -Location https://www.nuget.org/api/v2 -Trusted | Out-Null
}
'@

    Invoke-NativeCommand -FilePath $pwshPath -ArgumentList @(
        '-NoProfile',
        '-Command',
        $registerSourceCommand
    )

    Invoke-NativeCommand -FilePath $pwshPath -ArgumentList @(
        '-NoProfile',
        '-Command',
        "Install-Package Microsoft.Web.WebView2 -Scope CurrentUser -RequiredVersion $($script:WebView2PackageVersion) -Source nugetRepository -Force"
    )
}

function Resolve-PluginMetadata {
    $resolvedName = Read-WizardValue -Prompt 'Plugin name' -DefaultValue $PluginName
    if ([string]::IsNullOrWhiteSpace($resolvedName)) {
        throw 'Plugin name is required.'
    }

    $resolvedCompany = Read-WizardValue -Prompt 'Company name' -DefaultValue $(if ($CompanyName) { $CompanyName } else { 'YourCompany' })
    if ([string]::IsNullOrWhiteSpace($resolvedCompany)) {
        throw 'Company name is required.'
    }

    $resolvedType = if ($PluginType) {
        $PluginType
    } else {
        Read-WizardValue -Prompt 'Plugin type (Effect or Instrument)' -DefaultValue 'Effect'
    }

    if ($resolvedType -notin @('Effect', 'Instrument')) {
        throw "Unsupported plugin type '$resolvedType'. Choose Effect or Instrument."
    }

    $targetName = Convert-ToIdentifier -Value $resolvedName.Trim()
    $className = Convert-ToIdentifier -Value $targetName -Fallback 'Plugin'
    $companyIdentifier = Convert-ToIdentifier -Value $resolvedCompany.Trim() -Fallback 'Company'
    $pluginRoot = Join-Path $script:RepositoryRoot ('plugins/' + $targetName)
    $sourceRoot = Join-Path $pluginRoot 'Source'
    $injectedWorkspaceSpecs = @(Get-WorkspaceInjectionSpecs)

    [pscustomobject]@{
        PluginName = $targetName
        CompanyName = $resolvedCompany.Trim()
        PluginType = $resolvedType
        ProductName = $resolvedName.Trim()
        TargetName = $targetName
        ClassName = $className
        PluginRoot = $pluginRoot
        SourceRoot = $sourceRoot
        FormatsVariable = ($targetName.ToUpperInvariant() + '_FORMATS')
        ManufacturerCode = Convert-ToFourCharCode -Value $companyIdentifier -Fallback 'COMP'
        PluginCode = Convert-ToFourCharCode -Value $targetName -Fallback 'PLUG'
        IsSynthLiteral = if ($resolvedType -eq 'Instrument') { 'TRUE' } else { 'FALSE' }
        NeedsMidiInputLiteral = if ($resolvedType -eq 'Instrument') { 'TRUE' } else { 'FALSE' }
        AcceptsMidiLiteral = if ($resolvedType -eq 'Instrument') { 'true' } else { 'false' }
        InjectedWorkspaceSpecs = $injectedWorkspaceSpecs
    }
}

$platform = Get-HostPlatform
$metadata = Resolve-PluginMetadata

Write-InstallerLine -Level STEP -Message "Bootstrapping $($metadata.PluginName) on $($platform.Name)"
Write-InstallerLine -Level INFO -Message $platform.SharingMessage

[void](Invoke-IdempotentStep -Name 'Git preflight' -Test {
    (Test-Command -Name 'git').Available
} -Action {
    if ($IsWindows) {
        Ensure-WindowsPackage -PackageId 'Git.Git'
    } else {
        Ensure-MacPackage -PackageName 'git'
    }
})

[void](Invoke-IdempotentStep -Name 'CMake preflight' -Test {
    (Test-Command -Name 'cmake').Available
} -Action {
    if ($IsWindows) {
        Ensure-WindowsPackage -PackageId 'Kitware.CMake'
    } else {
        Ensure-MacPackage -PackageName 'cmake'
    }
})

[void](Invoke-IdempotentStep -Name 'Build toolchain preflight' -Test {
    Test-BuildToolchainReady
} -Action {
    Ensure-BuildToolchain
})

[void](Invoke-IdempotentStep -Name 'JUCE preflight' -Test {
    Test-JuceInstall -Path $platform.DefaultJucePath
} -Action {
    Install-JucePinned -Destination $platform.DefaultJucePath
})

if (-not $SkipSharing) {
    [void](Invoke-IdempotentStep -Name 'Multi-agent sharing setup' -Test {
        Test-MultiAgentSharingReady
    } -Action {
        $sharingArgs = @(
            '-File', $script:SetupSharingScript,
            '-ProjectRoot', $script:RepositoryRoot,
            '-UserHome', $platform.HomePath
        )

        if ($DryRun) {
            $sharingArgs += '-DryRun'
        }

        Invoke-NativeCommand -FilePath (Get-CurrentPwshPath) -ArgumentList $sharingArgs
    })
}

Write-InstallerLine -Level STEP -Message 'Preflight summary'
Write-InstallerLine -Level INFO -Message "Platform: $($platform.Name)"
Write-InstallerLine -Level INFO -Message "Plugin: $($metadata.ProductName) -> plugins/$($metadata.PluginName) ($($metadata.PluginType))"
Write-InstallerLine -Level INFO -Message "Company: $($metadata.CompanyName)"
Write-InstallerLine -Level INFO -Message "Git: $(Get-ToolVersionLine -CommandName 'git')"
Write-InstallerLine -Level INFO -Message "CMake: $(Get-ToolVersionLine -CommandName 'cmake')"
Write-InstallerLine -Level INFO -Message "JUCE path: $($platform.DefaultJucePath)"
Write-InstallerLine -Level INFO -Message "CMake preset: cmake --preset $($platform.ConfigurePreset)"

[void](Invoke-IdempotentStep -Name 'Plugin scaffold generation' -Test {
    Test-PluginScaffold -Metadata $metadata
} -Action {
    New-PluginScaffold -Metadata $metadata
})

[void](Invoke-IdempotentStep -Name 'Copilot skill directory registration' -Test {
    Test-CopilotSkillDirectoryRegistered -Metadata $metadata
} -Action {
    Register-CopilotSkillDirectory -Metadata $metadata
})

[void](Invoke-IdempotentStep -Name 'Gemini project registration' -Test {
    Test-GeminiProjectRegistered -Metadata $metadata
} -Action {
    Register-GeminiProject -Metadata $metadata
})

[void](Invoke-IdempotentStep -Name 'Codex trusted project registration' -Test {
    Test-CodexTrustedProjectRegistered -Metadata $metadata
} -Action {
    Register-CodexTrustedProject -Metadata $metadata
})

if (Test-ProjectRequiresWindowsWebView2) {
    [void](Invoke-IdempotentStep -Name 'WebView2 package preflight' -Test {
        [bool](Get-WebView2PackageRoot)
    } -Action {
        Install-WebView2Package
    })
}

[void](Invoke-IdempotentStep -Name 'CMake configure validation' -Test {
    Test-CMakePresetValidationReady -Platform $platform
} -Action {
    Invoke-CMakePresetValidation -Platform $platform
})

Write-InstallerLine -Level OK -Message "Bootstrap complete for $($metadata.ProductName)."
