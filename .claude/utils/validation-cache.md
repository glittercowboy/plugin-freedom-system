# Validation Cache Utilities

PowerShell utilities for caching deterministic validation results under `.claude/cache/validation-results.json`.

## Import

Use dot-sourcing from PowerShell when a script or wrapper needs cache access:

```powershell
. ./.claude/utils/validation-cache.ps1
```

## Entry Points

### `Initialize-ValidationCache`
Creates the cache directory and file if they do not exist.

```powershell
Initialize-ValidationCache
Initialize-ValidationCache -CacheFile $env:TEMP\validation-results.json
```

### `Get-ValidationChecksum`
Returns a SHA-256 hash for a file using `Get-FileHash`.

```powershell
$hash = Get-ValidationChecksum -Path .\plugins\MyPlugin\CMakeLists.txt
```

### `Test-ValidationCacheHit`
Checks whether a cached result still matches the current inputs.

```powershell
Test-ValidationCacheHit -Validator contract-checksums -Plugin MyPlugin -Inputs @('.\plugins\MyPlugin\CMakeLists.txt')
```

### `Get-ValidationCachedResult`
Reads the cached `result` payload for a validator/plugin pair.

```powershell
$result = Get-ValidationCachedResult -Validator contract-checksums -Plugin MyPlugin
```

### `Set-ValidationCacheResult`
Writes a cache entry with a TTL in hours.

```powershell
Set-ValidationCacheResult `
  -Validator contract-checksums `
  -Plugin MyPlugin `
  -DurationHours 24 `
  -Result @{ status = 'success'; findings = @(); data = @{} } `
  -Inputs @('.\plugins\MyPlugin\CMakeLists.txt')
```

### `Clear-ValidationCache`
Removes entries whose key matches a regular expression. Use `*` to clear everything.

```powershell
Clear-ValidationCache -Pattern '.*:MyPlugin'
Clear-ValidationCache -Pattern '*'
```

### `Remove-ExpiredCacheEntries`
Drops entries whose `expires_at` timestamp is in the past.

```powershell
Remove-ExpiredCacheEntries
```

## Cache Contract

The PowerShell port keeps the same JSON shape as the Bash implementation:

```json
{
  "contract-checksums:MyPlugin": {
    "timestamp": "2025-11-13T10:30:00Z",
    "expires_at": "2025-11-14T10:30:00Z",
    "inputs": {
      "plugins/MyPlugin/CMakeLists.txt": "sha256..."
    },
    "result": {
      "status": "success",
      "findings": [],
      "data": {}
    }
  }
}
```

## Call Pattern

1. Dot-source the script.
2. Call `Initialize-ValidationCache` before reading or writing.
3. Use `Test-ValidationCacheHit` before expensive validation work.
4. On a miss, run the validation and store the outcome with `Set-ValidationCacheResult`.
5. Run `Remove-ExpiredCacheEntries` or `Clear-ValidationCache` when wrappers need cleanup.

## Notes

- The cache file is JSON and should remain interoperable with existing state.
- The PowerShell functions use native primitives only: `Get-FileHash`, `ConvertFrom-Json`, and `ConvertTo-Json -Depth 16`.
- Input paths are stored as provided, with wildcard matches resolved to repository-relative paths when possible.
