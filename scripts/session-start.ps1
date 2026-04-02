[CmdletBinding()]
param()

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
$PSNativeCommandUseErrorActionPreference = $true

$script:RepositoryRoot = Split-Path -Parent $PSScriptRoot
$script:HelperModulePath = Join-Path $PSScriptRoot 'lib/windows-automation.psm1'
$script:ValidationCachePath = Join-Path $script:RepositoryRoot '.claude/utils/validation-cache.ps1'
$script:Errors = 0
$script:Warnings = 0

if (-not (Test-Path -LiteralPath $script:HelperModulePath)) {
    throw "Required helper module not found: $script:HelperModulePath"
}

if (-not (Test-Path -LiteralPath $script:ValidationCachePath)) {
    throw "Validation cache helper not found: $script:ValidationCachePath"
}

Import-Module $script:HelperModulePath -Force
. $script:ValidationCachePath

function Write-SessionLog {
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
}

function Resolve-JucePath {
    [CmdletBinding()]
    param()

    $config = Get-SystemConfig
    foreach ($candidatePath in @(
        'juce_path',
        'jucePath',
        'windows.juce_path',
        'windows.jucePath'
    )) {
        $cursor = $config
        foreach ($part in $candidatePath.Split('.')) {
            if ($null -eq $cursor) {
                break
            }

            if ($cursor -is [hashtable]) {
                if (-not $cursor.ContainsKey($part)) {
                    $cursor = $null
                    break
                }

                $cursor = $cursor[$part]
                continue
            }

            $property = $cursor.PSObject.Properties[$part]
            if ($null -eq $property) {
                $cursor = $null
                break
            }

            $cursor = $property.Value
        }

        if ($cursor -and (Test-Path -LiteralPath ([string] $cursor))) {
            return [string] $cursor
        }
    }

    foreach ($candidate in @(
        'C:\JUCE',
        'C:\Users\Public\JUCE',
        (Join-Path $env:USERPROFILE 'JUCE')
    )) {
        if ($candidate -and (Test-Path -LiteralPath $candidate)) {
            return $candidate
        }
    }

    return $null
}

function Write-ToolState {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string] $ToolName,

        [switch] $Required
    )

    $toolState = Get-ToolState -Name $ToolName
    if ($toolState.Available) {
        Write-SessionLog -Level OK -Message "$ToolName found at $($toolState.Path)" -LogFile $script:LogFile | Out-Null
        return
    }

    if ($Required) {
        $script:Errors++
        Write-SessionLog -Level ERR -Message "$ToolName was not found. Install it and ensure it is available on PATH." -LogFile $script:LogFile | Out-Null
        return
    }

    $script:Warnings++
    Write-SessionLog -Level WARN -Message "$ToolName not found; optional for session start." -LogFile $script:LogFile | Out-Null
}

try {
    $logPath = New-WindowsLogFilePath -Name 'session-start'
    $script:LogFile = $logPath
    Initialize-ValidationCache | Out-Null

    Write-SessionLog -Message 'Windows session start validation' -LogFile $logPath | Out-Null
    Write-SessionLog -Message "Repository root: $script:RepositoryRoot" -LogFile $logPath | Out-Null
    Write-SessionLog -Message "Validation cache: $(Get-ValidationCachePath)" -LogFile $logPath | Out-Null

    Remove-ExpiredCacheEntries
    Write-SessionLog -Level OK -Message 'Expired validation cache entries removed' -LogFile $logPath | Out-Null

    Write-ToolState -ToolName 'cmake' -Required
    Write-ToolState -ToolName 'git' -Required
    Write-ToolState -ToolName 'vswhere'
    Write-ToolState -ToolName 'msbuild'
    Write-ToolState -ToolName 'pluginval'

    $jucePath = Resolve-JucePath
    if ($jucePath) {
        Write-SessionLog -Level OK -Message "JUCE found at $jucePath" -LogFile $logPath | Out-Null
    }
    else {
        Write-SessionLog -Level WARN -Message 'JUCE path not configured or found in common Windows locations.' -LogFile $logPath | Out-Null
    }

    $systemConfig = Get-SystemConfig
    if ($systemConfig) {
        Write-SessionLog -Message 'System config loaded successfully' -LogFile $logPath | Out-Null
    }

    if ($script:Errors -gt 0) {
        Write-SessionLog -Level WARN -Message "$script:Errors critical dependency issue(s) found; session continues but builds may fail." -LogFile $logPath | Out-Null
    }

    if ($script:Warnings -gt 0) {
        Write-SessionLog -Level WARN -Message "$script:Warnings optional dependency warning(s) found." -LogFile $logPath | Out-Null
    }

    Write-SessionLog -Level OK -Message 'Windows session start checks completed' -LogFile $logPath | Out-Null
    exit 0
}
catch {
    if ($script:LogFile) {
        Write-SessionLog -Level ERR -Message $_.Exception.Message -LogFile $script:LogFile | Out-Null
    }
    else {
        Write-Error $_
    }

    exit 1
}
