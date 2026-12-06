[CmdletBinding()]
param(
    [Parameter(ValueFromRemainingArguments = $true)]
    [string[]] $RawArgs
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
$PSNativeCommandUseErrorActionPreference = $true

$script:RepositoryRoot = Split-Path -Parent $PSScriptRoot
$script:HelperModulePath = Join-Path $PSScriptRoot 'lib/windows-automation.psm1'

if (-not (Test-Path -LiteralPath $script:HelperModulePath)) {
    throw "Required helper module not found: $script:HelperModulePath"
}

Import-Module $script:HelperModulePath -Force

function Show-Usage {
    @(
        'Usage: build-and-install.ps1 <PluginName> [--dry-run] [--no-install] [--verbose] [--reconfigure] [--user] [--preset <name>] [-Vst3InstallDir <path>]'
        ''
        'Arguments:'
        '  <PluginName>       Name of plugin directory in plugins/'
        '  --dry-run           Show commands without executing'
        '  --no-install        Build only, skip installation'
        '  --verbose           Show detailed output'
        '  --reconfigure       Force CMake reconfiguration (delete build/ first)'
        '  --user              Install for the current user without admin (%LOCALAPPDATA%\Programs\Common\VST3 and \CLAP)'
        '  --preset <name>     Use a CMakePresets.json configure preset (e.g. windows-vs2026, windows-ninja-release)'
        '  -Vst3InstallDir     Override VST3 installation directory'
    ) -join [Environment]::NewLine
}

function Parse-Arguments {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string[]] $RawArgs
    )

    if (-not $RawArgs -or $RawArgs.Count -eq 0) {
        throw (Show-Usage)
    }

    $state = [ordered]@{
        PluginName = $null
        DryRun = $false
        NoInstall = $false
        Verbose = $false
        Reconfigure = $false
        Vst3InstallDir = $null
        User = $false
        Preset = $null
    }

    for ($i = 0; $i -lt $RawArgs.Count; $i++) {
        $arg = $RawArgs[$i]

        switch -Regex ($arg) {
            '^-{1,2}dry-run$' {
                $state.DryRun = $true
                continue
            }
            '^-{1,2}no-install$' {
                $state.NoInstall = $true
                continue
            }
            '^-{1,2}verbose$' {
                $state.Verbose = $true
                continue
            }
            '^-{1,2}reconfigure$' {
                $state.Reconfigure = $true
                continue
            }
            '^-{1,2}user$' {
                $state.User = $true
                continue
            }
            '^-{1,2}preset$' {
                $i++
                if ($i -ge $RawArgs.Count) {
                    throw 'Missing value for --preset.'
                }

                $state.Preset = $RawArgs[$i]
                continue
            }
            '^-{1,2}Vst3InstallDir$' {
                $i++
                if ($i -ge $RawArgs.Count) {
                    throw 'Missing value for -Vst3InstallDir.'
                }

                $state.Vst3InstallDir = $RawArgs[$i]
                continue
            }
            default {
                if ($arg.StartsWith('-')) {
                    throw "Unknown flag: $arg"
                }

                if ($null -eq $state.PluginName) {
                    $state.PluginName = $arg
                    continue
                }

                throw "Unexpected positional argument: $arg"
            }
        }
    }

    if ([string]::IsNullOrWhiteSpace([string] $state.PluginName)) {
        throw (Show-Usage)
    }

    [pscustomobject]$state
}

function Initialize-ExecutionState {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [pscustomobject] $ArgsState
    )

    $logFile = New-WindowsLogFilePath -Name $ArgsState.PluginName
    $buildDir = Join-Path $script:RepositoryRoot 'build'
    $generator = 'Visual Studio 17 2022'
    if ($ArgsState.Preset) {
        $presets = Get-Content -Raw -LiteralPath (Join-Path $script:RepositoryRoot 'CMakePresets.json') | ConvertFrom-Json
        $preset = $presets.configurePresets | Where-Object name -eq $ArgsState.Preset
        if (-not $preset) { throw "Unknown preset: $($ArgsState.Preset)" }
        $buildDir = $preset.binaryDir.Replace('${sourceDir}', $script:RepositoryRoot)
        $generator = $preset.generator
    }
    $userRoot = Join-Path $env:LOCALAPPDATA 'Programs\Common'
    $vst3Dir = if ($ArgsState.Vst3InstallDir) { $ArgsState.Vst3InstallDir } elseif ($ArgsState.User) { Join-Path $userRoot 'VST3' } else { $null }
    $clapDir = if ($ArgsState.User) { Join-Path $userRoot 'CLAP' } else { Join-Path $env:CommonProgramFiles 'CLAP' }
    $pluginDir = Join-Path (Join-Path $script:RepositoryRoot 'plugins') $ArgsState.PluginName
    $cmakeListsPath = Join-Path $pluginDir 'CMakeLists.txt'

    $script:State = [pscustomobject]@{
        PluginName = $ArgsState.PluginName
        DryRun = [bool] $ArgsState.DryRun
        NoInstall = [bool] $ArgsState.NoInstall
        Verbose = [bool] $ArgsState.Verbose
        Reconfigure = [bool] $ArgsState.Reconfigure
        Vst3InstallDir = $vst3Dir
        ClapInstallDir = $clapDir
        Preset = $ArgsState.Preset
        LogFile = $logFile
        BuildDir = $buildDir
        PluginDir = $pluginDir
        CMakeListsPath = $cmakeListsPath
        ProductName = $null
        CMakeGenerator = $generator
        BuildConfiguration = 'Release'
        SourceVst3Artifact = $null
        InstallVst3Path = $null
        AdminRequired = $false
        BuildClap = $false
    }

    @(
        "Build started at $([DateTimeOffset]::UtcNow.ToString('yyyy-MM-ddTHH:mm:ssZ'))"
        "Plugin: $($script:State.PluginName)"
        "Flags: DRY_RUN=$($script:State.DryRun) NO_INSTALL=$($script:State.NoInstall) VERBOSE=$($script:State.Verbose) RECONFIGURE=$($script:State.Reconfigure)"
        $val = if ($script:State.Vst3InstallDir) { $script:State.Vst3InstallDir } else { '<default>' }
        "Vst3InstallDir: $val"
        '---'
    ) | Set-Content -LiteralPath $logFile -Encoding utf8

    Write-WindowsLog -Level INFO -Message "Log file: $logFile" -LogFile $logFile | Out-Null

    $script:ToolStates = [pscustomobject]@{
        CMake = Get-ToolState -Name 'cmake'
        Ninja = Get-ToolState -Name 'ninja'
        Pluginval = Get-ToolState -Name 'pluginval'
    }
}

function Write-Phase {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string] $Label
    )

    Write-Host ''
    Write-WindowsLog -Level INFO -Message $Label -LogFile $script:State.LogFile
}

function Write-PhaseSkip {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string] $Label,

        [Parameter(Mandatory)]
        [string] $Reason
    )

    Write-WindowsLog -Level INFO -Message "$Label (skipped: $Reason)" -LogFile $script:State.LogFile
}

function Resolve-ProductName {
    [CmdletBinding()]
    param()

    $raw = Get-Content -Raw -LiteralPath $script:State.CMakeListsPath
    $match = [regex]::Match($raw, 'PRODUCT_NAME\s+"([^"]+)"')
    if ($match.Success) {
        return $match.Groups[1].Value.Trim()
    }

    return $script:State.PluginName
}

function Assert-RequiredEnvironment {
    [CmdletBinding()]
    param()

    if (-not (Test-Path -LiteralPath $script:State.PluginDir)) {
        throw "Plugin directory not found: $($script:State.PluginDir)"
    }

    if (-not (Test-Path -LiteralPath $script:State.CMakeListsPath)) {
        throw "CMakeLists.txt not found: $($script:State.CMakeListsPath)"
    }

    Write-WindowsLog -Level INFO -Message "Checking plugin directory: $($script:State.PluginDir)" -LogFile $script:State.LogFile | Out-Null
    Write-WindowsLog -Level INFO -Message "Checking CMakeLists.txt: $($script:State.CMakeListsPath)" -LogFile $script:State.LogFile | Out-Null

    $cmakeState = $script:ToolStates.CMake
    if ($cmakeState.Available) {
        Write-WindowsLog -Level OK -Message "CMake found at $($cmakeState.Path)" -LogFile $script:State.LogFile | Out-Null
    }
    elseif ($script:State.DryRun) {
        Write-WindowsLog -Level WARN -Message 'CMake not found during dry-run; would fail in a real build.' -LogFile $script:State.LogFile | Out-Null
    }
    else {
        throw 'CMake not found. Install CMake and ensure it is available on PATH.'
    }

    try {
        $vsPath = Get-VsInstallationPath
        $msbuildPath = Get-MsBuildPath
        Write-WindowsLog -Level OK -Message "Visual Studio detected at $vsPath" -LogFile $script:State.LogFile | Out-Null
        Write-WindowsLog -Level OK -Message "MSBuild detected at $msbuildPath" -LogFile $script:State.LogFile | Out-Null
        # Ninja needs cl.exe on PATH: enter the VS developer shell when the caller has not
        if ($script:State.CMakeGenerator -eq 'Ninja' -and -not (Get-Command cl.exe -ErrorAction SilentlyContinue)) {
            # Launch-VsDevShell.ps1 needs vswhere on PATH; the DevShell module does not
            # An existing build dir pins its cl.exe: use that VS, or its headers will not match the compiler
            $devVs = $vsPath
            $cache = Join-Path $script:State.BuildDir 'CMakeCache.txt'
            if ((Test-Path -LiteralPath $cache) -and ((Get-Content -Raw -LiteralPath $cache) -match 'CMAKE_CXX_COMPILER:\w+=(.+?)[/\\]VC[/\\]Tools')) {
                $devVs = $Matches[1]
            }
            Import-Module (Join-Path $devVs 'Common7\Tools\Microsoft.VisualStudio.DevShell.dll')
            Enter-VsDevShell -VsInstallPath $devVs -SkipAutomaticLocation -DevCmdArguments '-arch=x64 -host_arch=x64' | Out-Null
            Write-WindowsLog -Level OK -Message 'Entered the Visual Studio developer shell for Ninja' -LogFile $script:State.LogFile | Out-Null
        }
    }
    catch {
        if ($script:State.DryRun) {
            Write-WindowsLog -Level WARN -Message "Visual Studio/MSBuild not found during dry-run; would fail in a real build. $($_.Exception.Message)" -LogFile $script:State.LogFile | Out-Null
        }
        else {
            throw "Visual Studio 2022 / MSBuild not found. Install Visual Studio Build Tools or a full Visual Studio 2022 instance. $($_.Exception.Message)"
        }
    }

    if ($script:ToolStates.Ninja.Available) {
        Write-WindowsLog -Level INFO -Message "Ninja found at $($script:ToolStates.Ninja.Path) (optional)" -LogFile $script:State.LogFile | Out-Null
    }
    else {
        Write-WindowsLog -Level INFO -Message 'Ninja not found; optional on the Visual Studio generator path.' -LogFile $script:State.LogFile | Out-Null
    }

    if ($script:ToolStates.Pluginval.Available) {
        Write-WindowsLog -Level INFO -Message "pluginval found at $($script:ToolStates.Pluginval.Path)" -LogFile $script:State.LogFile | Out-Null
    }
    elseif ($script:State.DryRun) {
        Write-WindowsLog -Level WARN -Message 'pluginval not found during dry-run; install it before running real validation.' -LogFile $script:State.LogFile | Out-Null
    }
    else {
        Write-WindowsLog -Level WARN -Message 'pluginval not found; phase 7 will only be able to verify file existence if validation tooling stays unavailable.' -LogFile $script:State.LogFile | Out-Null
    }
}

function Invoke-CMakeConfigure {
    [CmdletBinding()]
    param()

    # A plugin created after the last configure has no build subfolder yet: configure again (incremental, fast)
    $pluginBuildDir = Join-Path (Join-Path $script:State.BuildDir 'plugins') $script:State.PluginName
    if ((Test-Path -LiteralPath $script:State.BuildDir) -and -not $script:State.Reconfigure -and (Test-Path -LiteralPath $pluginBuildDir)) {
        Write-WindowsLog -Level INFO -Message "Build directory exists, skipping configure (use --reconfigure to force)" -LogFile $script:State.LogFile | Out-Null
        return
    }

    if ((Test-Path -LiteralPath $script:State.BuildDir) -and $script:State.Reconfigure) {
        Write-WindowsLog -Level INFO -Message "Removing build directory for reconfiguration: $($script:State.BuildDir)" -LogFile $script:State.LogFile | Out-Null
        if (-not $script:State.DryRun) {
            Remove-Item -LiteralPath $script:State.BuildDir -Recurse -Force
        }
    }

    $args = if ($script:State.Preset) {
        @('--preset', $script:State.Preset)
    }
    else {
        @('-S', $script:RepositoryRoot, '-B', $script:State.BuildDir, '-G', $script:State.CMakeGenerator, '-A', 'x64')
    }

    Write-WindowsLog -Level INFO -Message "Configuring CMake with $($script:State.CMakeGenerator) (DryRun=$($script:State.DryRun))" -LogFile $script:State.LogFile | Out-Null
    Invoke-Native -Exe 'cmake' -Args $args -LogFile $script:State.LogFile -DryRun:$script:State.DryRun | Out-Null
}

function Invoke-CMakeBuild {
    [CmdletBinding()]
    param()

    Write-WindowsLog -Level INFO -Message "Building $($script:State.PluginName) VST3 in $($script:State.BuildConfiguration)" -LogFile $script:State.LogFile | Out-Null
    $args = @(
        '--build', $script:State.BuildDir,
        '--config', $script:State.BuildConfiguration,
        '--target', "$($script:State.PluginName)_VST3",
        '--parallel'
    )

    Invoke-Native -Exe 'cmake' -Args $args -LogFile $script:State.LogFile -DryRun:$script:State.DryRun | Out-Null

    # CLAP target only exists when clap-juce-extensions was found at configure time (root CMakeLists.txt)
    $cache = Join-Path $script:State.BuildDir 'CMakeCache.txt'
    $script:State.BuildClap = (Test-Path -LiteralPath $cache) -and (Select-String -LiteralPath $cache -Pattern '^PFS_BUILD_CLAP:BOOL=ON' -Quiet)
    if ($script:State.BuildClap) {
        Write-WindowsLog -Level INFO -Message "Building $($script:State.PluginName) CLAP" -LogFile $script:State.LogFile | Out-Null
        $args[-2] = "$($script:State.PluginName)_CLAP"
        Invoke-Native -Exe 'cmake' -Args $args -LogFile $script:State.LogFile -DryRun:$script:State.DryRun | Out-Null
    }
}

function Install-ClapBundle {
    [CmdletBinding()]
    param()

    if (-not $script:State.BuildClap) {
        Write-WindowsLog -Level INFO -Message 'CLAP not built (clap-juce-extensions not found); skipping' -LogFile $script:State.LogFile | Out-Null
        return
    }

    $source = [System.IO.Path]::Combine($script:State.BuildDir, 'plugins', $script:State.PluginName, "$($script:State.PluginName)_artefacts", 'Release', 'CLAP', "$($script:State.ProductName).clap")
    $root = $script:State.ClapInstallDir
    if ($script:State.DryRun) {
        Write-WindowsLog -Level INFO -Message "Dry-run would copy $source to $root" -LogFile $script:State.LogFile | Out-Null
        return
    }
    if (-not (Test-Path -LiteralPath $source)) {
        throw "CLAP build artifact not found: $source"
    }
    if ((Test-PathRequiresElevation -Path $root) -and -not (Test-IsAdministrator)) {
        Write-WindowsLog -Level WARN -Message "CLAP not installed: '$root' needs admin. Re-run with --user to install to %LOCALAPPDATA%\Programs\Common\CLAP" -LogFile $script:State.LogFile | Out-Null
        return
    }
    New-Item -ItemType Directory -Force -Path $root | Out-Null
    Copy-Item -LiteralPath $source -Destination $root -Force
    Write-WindowsLog -Level OK -Message "Installed CLAP to $(Join-Path $root "$($script:State.ProductName).clap")" -LogFile $script:State.LogFile | Out-Null
}

function Get-WindowsVst3InstallRoot {
    [CmdletBinding()]
    param()

    Get-WindowsVst3InstallPath -OverridePath $script:State.Vst3InstallDir
}

function Get-SourceVst3ArtifactPath {
    [CmdletBinding()]
    param()

    [System.IO.Path]::Combine(
        $script:State.BuildDir,
        'plugins',
        $script:State.PluginName,
        "$($script:State.PluginName)_artefacts",
        'Release',
        'VST3',
        "$($script:State.ProductName).vst3"
    )
}

function Remove-ExistingVst3Install {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string] $InstallRoot
    )

    $installTarget = Join-Path $InstallRoot "$($script:State.ProductName).vst3"
    if (Test-Path -LiteralPath $installTarget) {
        Write-WindowsLog -Level INFO -Message "Removing old VST3: $installTarget" -LogFile $script:State.LogFile | Out-Null
        if (-not $script:State.DryRun) {
            Remove-Item -LiteralPath $installTarget -Recurse -Force
        }
    }
    else {
        Write-WindowsLog -Level INFO -Message "No old VST3 found at $installTarget" -LogFile $script:State.LogFile | Out-Null
    }
}

function Install-Vst3Bundle {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string] $InstallRoot
    )

    $script:State.SourceVst3Artifact = Get-SourceVst3ArtifactPath
    $script:State.InstallVst3Path = Join-Path $InstallRoot "$($script:State.ProductName).vst3"
    $script:State.AdminRequired = Test-PathRequiresElevation -Path $InstallRoot

    Write-WindowsLog -Level INFO -Message "VST3 install root: $InstallRoot" -LogFile $script:State.LogFile
    Write-WindowsLog -Level INFO -Message "Resolved VST3 install target: $($script:State.InstallVst3Path)" -LogFile $script:State.LogFile
    Write-WindowsLog -Level INFO -Message "Resolved source artifact: $($script:State.SourceVst3Artifact)" -LogFile $script:State.LogFile

    if ($script:State.AdminRequired -and -not (Test-IsAdministrator)) {
        if ($script:State.DryRun) {
            Write-WindowsLog -Level WARN -Message "Installation path '$InstallRoot' would require elevation in a real run; dry-run continues." -LogFile $script:State.LogFile | Out-Null
        }
        else {
            throw "Installation path '$InstallRoot' requires an elevated PowerShell session. Re-run as Administrator, or use --user to install to %LOCALAPPDATA%\Programs\Common\VST3."
        }
    }

    if ($script:State.DryRun) {
        Write-WindowsLog -Level INFO -Message "Dry-run install would copy the bundle into $InstallRoot" -LogFile $script:State.LogFile
        return
    }

    if (-not (Test-Path -LiteralPath $script:State.SourceVst3Artifact)) {
        throw "VST3 build artifact not found: $($script:State.SourceVst3Artifact)"
    }

    if (-not (Test-Path -LiteralPath $InstallRoot)) {
        New-Item -ItemType Directory -Force -Path $InstallRoot | Out-Null
    }

    Copy-Item -LiteralPath $script:State.SourceVst3Artifact -Destination $InstallRoot -Recurse -Force
    Write-WindowsLog -Level OK -Message "Installed VST3 bundle to $($script:State.InstallVst3Path)" -LogFile $script:State.LogFile | Out-Null
}

function Clear-WindowsDawCaches {
    [CmdletBinding()]
    param()

    $cacheRoots = @(
        @{
            Name = 'Ableton preferences'
            Root = if ($env:AppData) { Join-Path $env:AppData 'Ableton' } else { $null }
            Pattern = 'PluginScanDb*.txt'
        },
        @{
            Name = 'Ableton local data'
            Root = if ($env:LocalAppData) { Join-Path $env:LocalAppData 'Ableton' } else { $null }
            Pattern = 'PluginScanDb*.txt'
        }
    )

    $clearedAny = $false
    foreach ($cacheRoot in $cacheRoots) {
        $rootPath = $cacheRoot.Root
        if ([string]::IsNullOrWhiteSpace($rootPath) -or -not (Test-Path -LiteralPath $rootPath)) {
            Write-WindowsLog -Level INFO -Message "$($cacheRoot.Name) not found; skipping" -LogFile $script:State.LogFile | Out-Null
            continue
        }

        Write-WindowsLog -Level INFO -Message "Inspecting $($cacheRoot.Name): $rootPath" -LogFile $script:State.LogFile | Out-Null
        $matches = Get-ChildItem -LiteralPath $rootPath -Recurse -File -Filter $cacheRoot.Pattern -ErrorAction SilentlyContinue

        if (-not $matches) {
            Write-WindowsLog -Level INFO -Message "No known cache files found under $rootPath" -LogFile $script:State.LogFile | Out-Null
            continue
        }

        foreach ($match in $matches) {
            $clearedAny = $true
            if ($script:State.DryRun) {
                Write-WindowsLog -Level INFO -Message "Would clear cache file: $($match.FullName)" -LogFile $script:State.LogFile | Out-Null
            }
            else {
                Remove-Item -LiteralPath $match.FullName -Force
                Write-WindowsLog -Level OK -Message "Cleared cache file: $($match.FullName)" -LogFile $script:State.LogFile | Out-Null
            }
        }
    }

    if (-not $clearedAny) {
        Write-WindowsLog -Level INFO -Message 'No known Windows DAW cache files were discovered; skipped safe cache clearing.' -LogFile $script:State.LogFile | Out-Null
    }
}

function Verify-Installation {
    [CmdletBinding()]
    param()

    $installTarget = $script:State.InstallVst3Path
    $sourceArtifact = $script:State.SourceVst3Artifact

    Write-WindowsLog -Level INFO -Message "Phase 7 verification target: $installTarget" -LogFile $script:State.LogFile
    Write-WindowsLog -Level INFO -Message "Phase 7 source artifact: $sourceArtifact" -LogFile $script:State.LogFile

    if ($script:State.DryRun) {
        Write-WindowsLog -Level INFO -Message "Dry-run verification would check existence and freshness for the resolved VST3 target." -LogFile $script:State.LogFile
        return
    }

    if (-not (Test-Path -LiteralPath $installTarget)) {
        throw "VST3 not found at: $installTarget"
    }

    if (-not (Test-Path -LiteralPath $sourceArtifact)) {
        throw "Source VST3 artifact missing during verification: $sourceArtifact"
    }

    $installedItem = Get-Item -LiteralPath $installTarget
    $sourceItem = Get-Item -LiteralPath $sourceArtifact
    $ageSeconds = ([DateTimeOffset]::UtcNow - $installedItem.LastWriteTimeUtc).TotalSeconds
    $sourceAgeSeconds = ([DateTimeOffset]::UtcNow - $sourceItem.LastWriteTimeUtc).TotalSeconds

    Write-WindowsLog -Level OK -Message "Verified VST3 bundle exists at $installTarget" -LogFile $script:State.LogFile | Out-Null
    Write-WindowsLog -Level INFO -Message ("Installed VST3 age: {0:N0}s, source artifact age: {1:N0}s" -f $ageSeconds, $sourceAgeSeconds) -LogFile $script:State.LogFile | Out-Null

    if ($ageSeconds -gt 120) {
        Write-WindowsLog -Level WARN -Message "Installed bundle timestamp is older than 120 seconds; freshness may be stale." -LogFile $script:State.LogFile | Out-Null
    }
}

function Write-SkippedPhases {
    [CmdletBinding()]
    param()

    Write-PhaseSkip -Label 'Phase 3: Extract PRODUCT_NAME' -Reason '--no-install'
    Write-PhaseSkip -Label 'Phase 4: Remove Old Versions' -Reason '--no-install'
    Write-PhaseSkip -Label 'Phase 5: Install New Versions' -Reason '--no-install'
    Write-PhaseSkip -Label 'Phase 6: Clear DAW Caches' -Reason '--no-install'
    Write-PhaseSkip -Label 'Phase 7: Verification' -Reason '--no-install'
}

function Invoke-Plan {
    [CmdletBinding()]
    param()

    Write-Host '============================================================================'
    Write-Host "JUCE Plugin Build & Installation: $($script:State.PluginName)"
    Write-Host '============================================================================'

    Write-Phase 'Phase 1: Pre-flight Validation'
    Assert-RequiredEnvironment
    Write-WindowsLog -Level OK -Message 'Pre-flight validation passed' -LogFile $script:State.LogFile | Out-Null

    Write-Phase 'Phase 2: Build'
    Invoke-CMakeConfigure
    Invoke-CMakeBuild
    Write-WindowsLog -Level OK -Message 'Build complete' -LogFile $script:State.LogFile | Out-Null

    if ($script:State.NoInstall) {
        Write-SkippedPhases
        return
    }

    Write-Phase 'Phase 3: Extract PRODUCT_NAME'
    $script:State.ProductName = Resolve-ProductName
    if ([string]::IsNullOrWhiteSpace($script:State.ProductName)) {
        $script:State.ProductName = $script:State.PluginName
    }
    Write-WindowsLog -Level OK -Message "Product name resolved: $($script:State.ProductName)" -LogFile $script:State.LogFile | Out-Null

    Write-Phase 'Phase 4: Remove Old Versions'
    $installRoot = Get-WindowsVst3InstallRoot
    Remove-ExistingVst3Install -InstallRoot $installRoot

    Write-Phase 'Phase 5: Install New Versions'
    Install-Vst3Bundle -InstallRoot $installRoot
    Install-ClapBundle

    Write-Phase 'Phase 6: Clear DAW Caches'
    Clear-WindowsDawCaches

    Write-Phase 'Phase 7: Verification'
    Verify-Installation

    Write-Host ''
    Write-Host '============================================================================'
    Write-WindowsLog -Level OK -Message 'Build and installation complete!' -LogFile $script:State.LogFile | Out-Null
    Write-Host '============================================================================'
}

try {
    $parsedArgs = Parse-Arguments -RawArgs $RawArgs
    Initialize-ExecutionState -ArgsState $parsedArgs
    Invoke-Plan
}
catch {
    $logFile = if ((Test-Path variable:script:State) -and $script:State) { $script:State.LogFile } else { $null }
    Write-WindowsLog -Level ERR -Message $_.Exception.Message -LogFile $logFile

    exit 1
}

exit 0
