[CmdletBinding()]
param(
    [Parameter(ValueFromRemainingArguments = $true)]
    [string[]] $RawArgs
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
$PSNativeCommandUseErrorActionPreference = $true

$delegate = Join-Path $PSScriptRoot 'build-and-install.ps1'
if (-not (Test-Path -LiteralPath $delegate)) {
    throw "Required build script not found: $delegate"
}

& $delegate @RawArgs
exit $LASTEXITCODE
