Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
$PSNativeCommandUseErrorActionPreference = $true

$script:RepositoryRoot = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
$script:SystemConfigPath = Join-Path $script:RepositoryRoot '.claude/system-config.json'

function Get-ProgramFilesX86Path {
    [CmdletBinding()]
    param()

    [System.Environment]::GetEnvironmentVariable('ProgramFiles(x86)')
}

function Initialize-WindowsAutomation {
    [CmdletBinding()]
    param()

    Set-StrictMode -Version Latest
    $ErrorActionPreference = 'Stop'
    $PSNativeCommandUseErrorActionPreference = $true

    [pscustomobject]@{
        RepositoryRoot = $script:RepositoryRoot
        SystemConfigPath = $script:SystemConfigPath
        NativeCommandErrorPreference = $PSNativeCommandUseErrorActionPreference
    }
}

function Get-RepositoryRoot {
    [CmdletBinding()]
    param()

    $script:RepositoryRoot
}

function Get-SystemConfig {
    [CmdletBinding()]
    param(
        [string] $Path = $script:SystemConfigPath
    )

    if (-not (Test-Path -LiteralPath $Path)) {
        return @{}
    }

    $raw = Get-Content -Raw -LiteralPath $Path
    if ([string]::IsNullOrWhiteSpace($raw)) {
        return @{}
    }

    $config = $raw | ConvertFrom-Json
    if ($null -eq $config) {
        return [pscustomobject]@{}
    }

    $config
}

function Get-ConfigValue {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [object] $Config,

        [Parameter(Mandatory)]
        [string] $Path
    )

    $cursor = $Config
    foreach ($part in $Path.Split('.')) {
        if ($null -eq $cursor) {
            return $null
        }

        if ($cursor -is [hashtable]) {
            if (-not $cursor.ContainsKey($part)) {
                return $null
            }

            $cursor = $cursor[$part]
            continue
        }

        $property = $cursor.PSObject.Properties[$part]
        if ($null -eq $property) {
            return $null
        }

        $cursor = $property.Value
    }

    $cursor
}

function Resolve-RepositoryRelativePath {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string] $Path
    )

    $fullPath = [System.IO.Path]::GetFullPath($Path)
    $root = [System.IO.Path]::GetFullPath((Get-Location).Path)

    if ($fullPath.StartsWith($root, [System.StringComparison]::OrdinalIgnoreCase)) {
        $relative = $fullPath.Substring($root.Length).TrimStart('\', '/')
        if ([string]::IsNullOrWhiteSpace($relative)) {
            return '.'
        }

        return $relative
    }

    $Path
}

function New-WindowsLogFilePath {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string] $Name,

        [string] $Root = 'logs'
    )

    $logDirectory = Join-Path -Path $Root -ChildPath $Name
    New-Item -ItemType Directory -Force -Path $logDirectory | Out-Null

    $stamp = Get-Date -Format 'yyyyMMdd_HHmmss'
    Join-Path -Path $logDirectory -ChildPath "build_$stamp.log"
}

function Write-WindowsLog {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string] $Message,

        [ValidateSet('INFO', 'OK', 'WARN', 'ERR')]
        [string] $Level = 'INFO',

        [string] $LogFile
    )

    $line = '{0} [{1}] {2}' -f ([DateTimeOffset]::UtcNow.ToString('yyyy-MM-ddTHH:mm:ssZ')), $Level, $Message
    Write-Host $line

    if ($LogFile) {
        Add-Content -LiteralPath $LogFile -Value $line -Encoding utf8NoBOM
    }

    $line
}

function Invoke-Native {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string] $Exe,

        [string[]] $Args = @(),

        [string] $LogFile,

        [switch] $DryRun
    )

    $prettyArgs = foreach ($arg in $Args) {
        if ($arg -match '\s') {
            '"' + $arg + '"'
        }
        else {
            $arg
        }
    }

    Write-WindowsLog -Level INFO -Message ("$ $Exe " + ($prettyArgs -join ' ')) -LogFile $LogFile | Out-Null

    if ($DryRun) {
        return [pscustomobject]@{
            Exe = $Exe
            Args = $Args
            ExitCode = 0
            DryRun = $true
        }
    }

    if ($LogFile -and -not (Test-Path -LiteralPath $LogFile)) {
        New-Item -ItemType File -Force -Path $LogFile | Out-Null
    }

    if ($LogFile) {
        & $Exe @Args 2>&1 | Tee-Object -FilePath $LogFile -Append | Out-Null
    }
    else {
        & $Exe @Args
    }

    $exitCode = $LASTEXITCODE
    if ($exitCode -ne 0) {
        throw "Native command failed with exit code ${exitCode}: $Exe"
    }

    [pscustomobject]@{
        Exe = $Exe
        Args = $Args
        ExitCode = $exitCode
        DryRun = $false
    }
}

function Resolve-CommandPath {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string[]] $Names
    )

    foreach ($name in $Names) {
        $command = Get-Command -Name $name -ErrorAction SilentlyContinue | Select-Object -First 1
        if ($null -ne $command) {
            $resolvedPath = $command.Path
            if (-not $resolvedPath) {
                $resolvedPath = $command.Source
            }
            if (-not $resolvedPath) {
                $resolvedPath = $command.Definition
            }

            return [pscustomobject]@{
                Name = $command.Name
                Path = $resolvedPath
                Source = 'PATH'
            }
        }
    }

    $null
}

function Get-VsWherePath {
    [CmdletBinding()]
    param()

    $fromPath = Resolve-CommandPath -Names @('vswhere.exe', 'vswhere')
    if ($fromPath) {
        return $fromPath.Path
    }

    $programFilesX86 = Get-ProgramFilesX86Path
    if ($programFilesX86) {
        $candidate = Join-Path -Path $programFilesX86 -ChildPath 'Microsoft Visual Studio\Installer\vswhere.exe'
        if (Test-Path -LiteralPath $candidate) {
            return $candidate
        }
    }

    throw 'vswhere.exe not found. Install Visual Studio 2022 or Build Tools, or add vswhere.exe to PATH.'
}

function Get-VsInstallationPath {
    [CmdletBinding()]
    param()

    $vswhere = Get-VsWherePath
    $installationPath = & $vswhere -latest -products * -property installationPath
    if (-not $installationPath) {
        throw 'No Visual Studio installation found via vswhere.exe.'
    }

    $installationPath.Trim()
}

function Get-MsBuildPath {
    [CmdletBinding()]
    param()

    $vswhere = Get-VsWherePath
    $msbuild = & $vswhere -latest -products * -requires Microsoft.Component.MSBuild -find 'MSBuild\**\Bin\MSBuild.exe'
    if ($msbuild) {
        return ($msbuild | Select-Object -First 1).Trim()
    }

    $installationPath = Get-VsInstallationPath
    $fallback = Join-Path -Path $installationPath -ChildPath 'MSBuild\Current\Bin\MSBuild.exe'
    if (Test-Path -LiteralPath $fallback) {
        return $fallback
    }

    throw 'MSBuild.exe not found via vswhere.exe.'
}

function Get-PluginvalPath {
    [CmdletBinding()]
    param()

    $toolState = Get-ToolState -Name 'pluginval'
    if (-not $toolState.Available) {
        throw 'pluginval.exe not found. Install it, add it to PATH, or set a path override in .claude/system-config.json.'
    }

    $toolState.Path
}

function Get-ToolState {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string] $Name,

        [string] $SystemConfigPath = $script:SystemConfigPath
    )

    $normalizedName = $Name.Trim().ToLowerInvariant()
    $config = Get-SystemConfig -Path $SystemConfigPath

    switch ($normalizedName) {
        'pluginval' {
            $command = Resolve-CommandPath -Names @('pluginval.exe', 'pluginval')
            if ($command) {
                return [pscustomobject]@{
                    Name = 'pluginval'
                    Available = $true
                    Path = if ($command) { $command.Path } else { $null }
                    Source = 'PATH'
                }
            }

            $configuredPaths = @(
                'pluginval_path',
                'pluginvalPath',
                'windows.pluginval_path',
                'windows.pluginvalPath',
                'tools.pluginval.path',
                'validation.pluginval_path'
            )

            foreach ($candidatePath in $configuredPaths) {
                $configuredValue = Get-ConfigValue -Config $config -Path $candidatePath
                if (-not $configuredValue) {
                    continue
                }

                $resolvedValue = [string] $configuredValue
                if (-not [System.IO.Path]::IsPathRooted($resolvedValue)) {
                    $resolvedValue = Join-Path -Path (Get-RepositoryRoot) -ChildPath $resolvedValue
                }

                if (Test-Path -LiteralPath $resolvedValue) {
                    return [pscustomobject]@{
                        Name = 'pluginval'
                        Available = $true
                        Path = $resolvedValue
                        Source = $candidatePath
                    }
                }
            }

            $commonCandidates = @(
                'C:\ProgramData\chocolatey\bin\pluginval.exe',
                'C:\Program Files\pluginval\pluginval.exe'
            )

            foreach ($candidate in $commonCandidates) {
                if (Test-Path -LiteralPath $candidate) {
                    return [pscustomobject]@{
                        Name = 'pluginval'
                        Available = $true
                        Path = $candidate
                        Source = 'COMMON_PATH'
                    }
                }
            }

            return [pscustomobject]@{
                Name = 'pluginval'
                Available = $false
                Path = $null
                Source = $null
            }
        }

        'msbuild' {
            try {
                $path = Get-MsBuildPath
                return [pscustomobject]@{
                    Name = 'msbuild'
                    Available = $true
                    Path = $path
                    Source = 'VSWHERE'
                }
            }
            catch {
                return [pscustomobject]@{
                    Name = 'msbuild'
                    Available = $false
                    Path = $null
                    Source = $null
                    Error = $_.Exception.Message
                }
            }
        }

        'vswhere' {
            $command = Resolve-CommandPath -Names @('vswhere.exe', 'vswhere')
            return [pscustomobject]@{
                Name = 'vswhere'
                Available = [bool] $command
                Path = if ($command) { $command.Path } else { $null }
                Source = if ($command) { $command.Source } else { $null }
            }
        }

        'cmake' {
            $command = Resolve-CommandPath -Names @('cmake.exe', 'cmake')
            return [pscustomobject]@{
                Name = 'cmake'
                Available = [bool] $command
                Path = if ($command) { $command.Path } else { $null }
                Source = if ($command) { $command.Source } else { $null }
            }
        }

        default {
            $command = Resolve-CommandPath -Names @($Name, "$Name.exe")
            return [pscustomobject]@{
                Name = $Name
                Available = [bool] $command
                Path = if ($command) { $command.Path } else { $null }
                Source = if ($command) { $command.Source } else { $null }
            }
        }
    }
}

function Get-WindowsVst3InstallPath {
    [CmdletBinding()]
    param(
        [string] $OverridePath
    )

    if ($OverridePath) {
        return [System.IO.Path]::GetFullPath($OverridePath)
    }

    Join-Path -Path $env:ProgramFiles -ChildPath 'Common Files\VST3'
}

function Test-IsAdministrator {
    [CmdletBinding()]
    param()

    if (-not $IsWindows) {
        return $false
    }

    try {
        $identity = [System.Security.Principal.WindowsIdentity]::GetCurrent()
        $principal = [System.Security.Principal.WindowsPrincipal]::new($identity)
        return $principal.IsInRole([System.Security.Principal.WindowsBuiltInRole]::Administrator)
    }
    catch {
        return $false
    }
}

function Test-PathRequiresElevation {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string] $Path
    )

    $candidate = [System.IO.Path]::GetFullPath($Path)
    $protectedRoots = @()

    if ($env:ProgramFiles) {
        $protectedRoots += [System.IO.Path]::GetFullPath($env:ProgramFiles)
        $protectedRoots += [System.IO.Path]::GetFullPath((Join-Path -Path $env:ProgramFiles -ChildPath 'Common Files'))
    }

    $programFilesX86 = Get-ProgramFilesX86Path
    if ($programFilesX86) {
        $protectedRoots += [System.IO.Path]::GetFullPath($programFilesX86)
    }

    foreach ($root in $protectedRoots) {
        if ($candidate.StartsWith($root, [System.StringComparison]::OrdinalIgnoreCase)) {
            return $true
        }
    }

    $false
}

function Assert-WindowsInstallPathWritable {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string] $Path
    )

    if ((Test-PathRequiresElevation -Path $Path) -and -not (Test-IsAdministrator)) {
        throw "Installation path '$Path' requires an elevated PowerShell session. Re-run as Administrator or choose a writable override."
    }

    $true
}

function Get-WindowsInstallPaths {
    [CmdletBinding()]
    param(
        [string] $Vst3InstallPath
    )

    $vst3 = Get-WindowsVst3InstallPath -OverridePath $Vst3InstallPath

    [pscustomobject]@{
        Vst3 = $vst3
        RequiresElevation = Test-PathRequiresElevation -Path $vst3
        IsElevated = Test-IsAdministrator
        ProgramFiles = $env:ProgramFiles
        ProgramFilesX86 = Get-ProgramFilesX86Path
    }
}

Initialize-WindowsAutomation | Out-Null

Export-ModuleMember -Function @(
    'Assert-WindowsInstallPathWritable',
    'Get-MsBuildPath',
    'Get-PluginvalPath',
    'Get-RepositoryRoot',
    'Get-SystemConfig',
    'Get-ToolState',
    'Get-VsInstallationPath',
    'Get-WindowsInstallPaths',
    'Get-WindowsVst3InstallPath',
    'Initialize-WindowsAutomation',
    'Invoke-Native',
    'New-WindowsLogFilePath',
    'Test-IsAdministrator',
    'Test-PathRequiresElevation',
    'Write-WindowsLog'
)
