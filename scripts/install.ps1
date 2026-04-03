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
        (Join-Path $Metadata.SourceRoot 'PluginEditor.cpp')
    )

    foreach ($file in $requiredFiles) {
        if (-not (Test-Path -LiteralPath $file -PathType Leaf)) {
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

    Write-Utf8File -Path (Join-Path $Metadata.PluginRoot 'CMakeLists.txt') -Content (Get-PluginCMakeTemplate -Metadata $Metadata)
    Write-Utf8File -Path (Join-Path $Metadata.SourceRoot 'PluginProcessor.h') -Content (Get-PluginProcessorHeaderTemplate -Metadata $Metadata)
    Write-Utf8File -Path (Join-Path $Metadata.SourceRoot 'PluginProcessor.cpp') -Content (Get-PluginProcessorSourceTemplate -Metadata $Metadata)
    Write-Utf8File -Path (Join-Path $Metadata.SourceRoot 'PluginEditor.h') -Content (Get-PluginEditorHeaderTemplate -Metadata $Metadata)
    Write-Utf8File -Path (Join-Path $Metadata.SourceRoot 'PluginEditor.cpp') -Content (Get-PluginEditorSourceTemplate -Metadata $Metadata)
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

[void](Invoke-IdempotentStep -Name 'CMake configure validation' -Test {
    $false
} -Action {
    Invoke-CMakePresetValidation -Platform $platform
})

Write-InstallerLine -Level OK -Message "Bootstrap complete for $($metadata.ProductName)."
