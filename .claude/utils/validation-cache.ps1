Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$script:ValidationCacheDefaultPath = Join-Path -Path (Split-Path -Parent (Split-Path -Parent $PSScriptRoot)) -ChildPath '.claude/cache/validation-results.json'

function Get-ValidationCachePath {
    [CmdletBinding()]
    param(
        [string] $CacheFile = $script:ValidationCacheDefaultPath
    )

    $CacheFile
}

function Initialize-ValidationCache {
    [CmdletBinding()]
    param(
        [string] $CacheFile = $script:ValidationCacheDefaultPath
    )

    $cachePath = Get-ValidationCachePath -CacheFile $CacheFile
    $cacheDirectory = Split-Path -Parent $cachePath
    if ($cacheDirectory -and -not (Test-Path -LiteralPath $cacheDirectory)) {
        New-Item -ItemType Directory -Force -Path $cacheDirectory | Out-Null
    }

    if (-not (Test-Path -LiteralPath $cachePath)) {
        Set-Content -LiteralPath $cachePath -Value '{}' -Encoding utf8NoBOM
    }

    $cachePath
}

function Get-ValidationChecksum {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string] $Path
    )

    if (-not (Test-Path -LiteralPath $Path)) {
        throw "File not found: $Path"
    }

    (Get-FileHash -Algorithm SHA256 -LiteralPath $Path).Hash.ToLowerInvariant()
}

function Read-ValidationCache {
    [CmdletBinding()]
    param(
        [string] $CacheFile = $script:ValidationCacheDefaultPath
    )

    $cachePath = Initialize-ValidationCache -CacheFile $CacheFile
    $raw = Get-Content -Raw -LiteralPath $cachePath

    if ([string]::IsNullOrWhiteSpace($raw)) {
        return [ordered]@{}
    }

    $cache = $raw | ConvertFrom-Json -AsHashtable
    if ($null -eq $cache) {
        return [ordered]@{}
    }

    $cache
}

function Write-ValidationCache {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [hashtable] $Cache,

        [string] $CacheFile = $script:ValidationCacheDefaultPath
    )

    $cachePath = Initialize-ValidationCache -CacheFile $CacheFile
    $Cache | ConvertTo-Json -Depth 16 | Set-Content -LiteralPath $cachePath -Encoding utf8NoBOM
}

function Get-ValidationCacheKey {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string] $Validator,

        [Parameter(Mandatory)]
        [string] $Plugin
    )

    '{0}:{1}' -f $Validator, $Plugin
}

function Resolve-ValidationInputFiles {
    [CmdletBinding()]
    param(
        [Parameter(ValueFromPipeline)]
        [string[]] $Inputs
    )

    $resolved = New-Object System.Collections.Generic.List[object]

    foreach ($input in $Inputs) {
        if ([string]::IsNullOrWhiteSpace($input)) {
            continue
        }

        $isWildcard = $input -match '[\*\?\[]'
        if ($isWildcard) {
            $matches = Get-ChildItem -Path $input -File -ErrorAction SilentlyContinue
            foreach ($match in $matches) {
                $resolved.Add([pscustomobject]@{
                    Path = Resolve-RepositoryRelativePath -Path $match.FullName
                    Checksum = Get-ValidationChecksum -Path $match.FullName
                })
            }
            continue
        }

        if (-not (Test-Path -LiteralPath $input)) {
            continue
        }

        $resolved.Add([pscustomobject]@{
            Path = $input
            Checksum = Get-ValidationChecksum -Path $input
        })
    }

    $resolved
}

function Get-UtcTimestampString {
    [CmdletBinding()]
    param(
        [DateTimeOffset] $Timestamp = [DateTimeOffset]::UtcNow
    )

    $Timestamp.ToUniversalTime().ToString('yyyy-MM-ddTHH:mm:ssZ')
}

function ConvertTo-ValidationDateTimeOffset {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [object] $Value
    )

    if ($Value -is [DateTimeOffset]) {
        return $Value.ToUniversalTime()
    }

    if ($Value -is [DateTime]) {
        return [DateTimeOffset]::new($Value.ToUniversalTime())
    }

    return [DateTimeOffset]::Parse(
        [string] $Value,
        [System.Globalization.CultureInfo]::InvariantCulture,
        [System.Globalization.DateTimeStyles]::AssumeUniversal -bor [System.Globalization.DateTimeStyles]::AdjustToUniversal
    )
}

function ConvertTo-ValidationResultValue {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [object] $Result
    )

    if ($Result -is [string]) {
        $trimmed = $Result.Trim()
        if ($trimmed.StartsWith('{') -or $trimmed.StartsWith('[')) {
            try {
                return $trimmed | ConvertFrom-Json -ErrorAction Stop
            }
            catch {
                return $Result
            }
        }
    }

    $Result
}

function Test-ValidationCacheHit {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string] $Validator,

        [Parameter(Mandatory)]
        [string] $Plugin,

        [string[]] $Inputs,

        [string] $CacheFile = $script:ValidationCacheDefaultPath
    )

    $cache = Read-ValidationCache -CacheFile $CacheFile
    $key = Get-ValidationCacheKey -Validator $Validator -Plugin $Plugin

    if (-not $cache.ContainsKey($key)) {
        return $false
    }

    $entry = $cache[$key]
    if ($null -eq $entry) {
        return $false
    }

    $expiresAt = $entry.expires_at
    if (-not $expiresAt) {
        return $false
    }

    try {
        $expiry = ConvertTo-ValidationDateTimeOffset -Value $expiresAt
    }
    catch {
        return $false
    }

    if ($expiry -le [DateTimeOffset]::UtcNow) {
        return $false
    }

    $cachedInputs = @{}
    foreach ($pair in $entry.inputs.GetEnumerator()) {
        $cachedInputs[[string] $pair.Key] = [string] $pair.Value
    }

    $resolvedInputs = Resolve-ValidationInputFiles -Inputs $Inputs
    foreach ($input in $resolvedInputs) {
        if (-not $cachedInputs.ContainsKey($input.Path)) {
            return $false
        }

        if ($cachedInputs[$input.Path] -ne $input.Checksum) {
            return $false
        }
    }

    return $true
}

function Get-ValidationCachedResult {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string] $Validator,

        [Parameter(Mandatory)]
        [string] $Plugin,

        [string] $CacheFile = $script:ValidationCacheDefaultPath
    )

    $cache = Read-ValidationCache -CacheFile $CacheFile
    $key = Get-ValidationCacheKey -Validator $Validator -Plugin $Plugin

    if (-not $cache.ContainsKey($key)) {
        return $null
    }

    $cache[$key].result
}

function Set-ValidationCacheResult {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string] $Validator,

        [Parameter(Mandatory)]
        [string] $Plugin,

        [Parameter(Mandatory)]
        [int] $DurationHours,

        [Parameter(Mandatory)]
        [object] $Result,

        [string[]] $Inputs,

        [string] $CacheFile = $script:ValidationCacheDefaultPath
    )

    $cache = Read-ValidationCache -CacheFile $CacheFile
    $key = Get-ValidationCacheKey -Validator $Validator -Plugin $Plugin
    $timestamp = Get-UtcTimestampString
    $expiresAt = Get-UtcTimestampString -Timestamp ([DateTimeOffset]::UtcNow.AddHours($DurationHours))

    $inputChecksums = [ordered]@{}
    foreach ($input in Resolve-ValidationInputFiles -Inputs $Inputs) {
        $inputChecksums[$input.Path] = $input.Checksum
    }

    $cache[$key] = [ordered]@{
        timestamp = $timestamp
        expires_at = $expiresAt
        inputs = $inputChecksums
        result = (ConvertTo-ValidationResultValue -Result $Result)
    }

    Write-ValidationCache -Cache $cache -CacheFile $CacheFile
    $cache[$key]
}

function Clear-ValidationCache {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string] $Pattern,

        [string] $CacheFile = $script:ValidationCacheDefaultPath
    )

    $cache = Read-ValidationCache -CacheFile $CacheFile

    if ($Pattern -eq '*') {
        $emptyCache = [ordered]@{}
        Write-ValidationCache -Cache $emptyCache -CacheFile $CacheFile
        return
    }

    try {
        $regex = [regex]::new($Pattern)
    }
    catch {
        throw "Invalid cache pattern '$Pattern'. Use a valid regular expression or '*' to clear everything."
    }

    $filtered = [ordered]@{}
    foreach ($entry in $cache.GetEnumerator()) {
        if (-not $regex.IsMatch([string] $entry.Key)) {
            $filtered[$entry.Key] = $entry.Value
        }
    }

    Write-ValidationCache -Cache $filtered -CacheFile $CacheFile
}

function Remove-ExpiredCacheEntries {
    [CmdletBinding()]
    param(
        [string] $CacheFile = $script:ValidationCacheDefaultPath
    )

    $cache = Read-ValidationCache -CacheFile $CacheFile
    $now = [DateTimeOffset]::UtcNow
    $filtered = [ordered]@{}

    foreach ($entry in $cache.GetEnumerator()) {
        $value = $entry.Value
        if ($null -eq $value -or -not $value.expires_at) {
            continue
        }

        try {
            $expiresAt = ConvertTo-ValidationDateTimeOffset -Value $value.expires_at
        }
        catch {
            continue
        }

        if ($expiresAt -gt $now) {
            $filtered[$entry.Key] = $value
        }
    }

    Write-ValidationCache -Cache $filtered -CacheFile $CacheFile
}
