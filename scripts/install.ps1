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
$script:JucePinnedVersion = '8.0.12'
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
            HomePath = [System.Environment]::GetFolderPath('UserProfile')
            SharingMessage = 'Windows sharing uses Codex junctions, Copilot config updates, and Gemini probing.'
        }
    }

    [pscustomobject]@{
        Name = 'MacOS'
        DefaultJucePath = '/Applications/JUCE'
        ConfigurePreset = 'macos-default'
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

    [pscustomobject]@{
        PluginName = $resolvedName.Trim()
        CompanyName = $resolvedCompany.Trim()
        PluginType = $resolvedType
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
        $false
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
Write-InstallerLine -Level INFO -Message "Plugin: $($metadata.PluginName) ($($metadata.PluginType))"
Write-InstallerLine -Level INFO -Message "Company: $($metadata.CompanyName)"
Write-InstallerLine -Level INFO -Message "Git: $(Get-ToolVersionLine -CommandName 'git')"
Write-InstallerLine -Level INFO -Message "CMake: $(Get-ToolVersionLine -CommandName 'cmake')"
Write-InstallerLine -Level INFO -Message "JUCE path: $($platform.DefaultJucePath)"
Write-InstallerLine -Level OK -Message 'Preflight complete. Scaffold and configure steps will run next once enabled for this phase task.'
