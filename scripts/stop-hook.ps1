[CmdletBinding()]
param()

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
$PSNativeCommandUseErrorActionPreference = $true

$script:RepositoryRoot = Split-Path -Parent $PSScriptRoot
$pluginsPath = Join-Path $script:RepositoryRoot 'PLUGINS.md'

function Write-StopLog {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string] $Message
    )

    Write-Host $Message
}

try {
    if (-not (Test-Path -LiteralPath $pluginsPath)) {
        Write-StopLog 'No workflow in progress, skipping'
        exit 0
    }

    $content = Get-Content -Raw -LiteralPath $pluginsPath
    if ($content -notmatch '🚧') {
        Write-StopLog 'No workflow in progress, skipping'
        exit 0
    }

    $statusLine = ($content -split "`r?`n" | Where-Object { $_ -match '🚧' } | Select-Object -First 1)
    if (-not $statusLine) {
        Write-StopLog 'No workflow in progress, skipping'
        exit 0
    }

    $stageMatch = [regex]::Match($statusLine, 'Stage\s+(?<Stage>\d+)')
    if (-not $stageMatch.Success) {
        Write-StopLog 'No workflow in progress, skipping'
        exit 0
    }

    $currentStage = $stageMatch.Groups['Stage'].Value

    $lastCommit = git log -1 --format="%s"
    if ($LASTEXITCODE -ne 0) {
        throw 'Unable to inspect the last Git commit.'
    }

    if ($lastCommit -notmatch "Stage $currentStage") {
        Write-StopLog "⚠️ Warning: Stage $currentStage not committed"
        Write-StopLog "Expected commit for Stage $currentStage, found: $lastCommit"
        exit 1
    }

    Write-StopLog "Stage $currentStage properly committed"
    exit 0
}
catch {
    Write-Error $_
    exit 1
}
