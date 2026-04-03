#Requires -Version 7
<#
.SYNOPSIS
  Verifies multi-agent skill sharing is correctly configured.
  Checks: Codex junction health, Copilot config, SKILL.md spec compliance.
  Exits 0 if everything is OK, exits 1 if any issues found.

.PARAMETER ProjectRoot
  Root of this project. Defaults to parent of scripts/ directory.

.PARAMETER UserHome
  User home directory. Defaults to $env:USERPROFILE.
#>
param(
    [string]$ProjectRoot = (Resolve-Path "$PSScriptRoot\..").Path,
    [string]$UserHome    = $env:USERPROFILE
)

$issues = [System.Collections.Generic.List[string]]::new()
$claudeSkills = Join-Path $ProjectRoot ".claude\skills"

# ---------------------------------------------------------------------------
# CHECK 1 — Codex junction health
# ---------------------------------------------------------------------------
Write-Host "`n[CHECK 1] Codex junctions" -ForegroundColor Cyan
$codexSkills = Join-Path $UserHome ".codex\skills"

if (-not (Test-Path $codexSkills)) {
    $msg = "Codex skills dir not found: $codexSkills"
    $issues.Add($msg)
    Write-Host "  ✗ $msg" -ForegroundColor Red
} else {
    Get-ChildItem -Path $codexSkills -Directory | Where-Object { $_.Name -notlike ".*" } | ForEach-Object {
        $item      = Get-Item $_.FullName -Force -ErrorAction SilentlyContinue
        $isJunction = $item -and ($item.Attributes -band [System.IO.FileAttributes]::ReparsePoint)
        $hasSKILL  = Test-Path (Join-Path $_.FullName "SKILL.md")

        if ($isJunction -and $hasSKILL) {
            Write-Host "  ✓ JUNCTION  live   $($_.Name)" -ForegroundColor Green
        } elseif ($isJunction -and -not $hasSKILL) {
            Write-Host "  ✗ JUNCTION  STALE  $($_.Name)" -ForegroundColor Red
            $issues.Add("Codex: Stale junction (no SKILL.md) for $($_.Name)")
        } elseif (-not $isJunction -and $hasSKILL) {
            Write-Host "  ~ REAL_DIR  (not a junction)  $($_.Name)" -ForegroundColor Yellow
        } else {
            Write-Host "  ✗ REAL_DIR  no SKILL.md  $($_.Name)" -ForegroundColor Red
            $issues.Add("Codex: Real dir with no SKILL.md for $($_.Name)")
        }
    }

    # Check all project skill dirs have a corresponding junction in codex
    if (Test-Path $claudeSkills) {
        Get-ChildItem -Path $claudeSkills -Directory | ForEach-Object {
            if (-not (Test-Path (Join-Path $codexSkills $_.Name))) {
                $issues.Add("Codex: Missing junction for $($_.Name)")
                Write-Host "  ✗ MISSING   $($_.Name)" -ForegroundColor Red
            }
        }
    }
}

# ---------------------------------------------------------------------------
# CHECK 2 — Copilot config
# ---------------------------------------------------------------------------
Write-Host "`n[CHECK 2] Copilot config" -ForegroundColor Cyan
$copilotConfig = Join-Path $UserHome ".copilot\config.json"

if (-not (Test-Path $copilotConfig)) {
    $msg = "config.json not found at $copilotConfig"
    $issues.Add($msg)
    Write-Host "  ✗ $msg" -ForegroundColor Red
} else {
    try {
        $config = Get-Content $copilotConfig -Raw | ConvertFrom-Json

        if ($null -eq $config.skill_directories) {
            $issues.Add("Copilot: skill_directories key missing in config.json")
            Write-Host "  ✗ skill_directories key missing" -ForegroundColor Red
        } elseif ($config.skill_directories -contains $claudeSkills) {
            Write-Host "  ✓ skill_directories contains $claudeSkills" -ForegroundColor Green
            Write-Host "  Current entries:"
            $config.skill_directories | ForEach-Object { Write-Host "    - $_" }
        } else {
            $issues.Add("Copilot: skill_directories MISSING entry: $claudeSkills")
            Write-Host "  ✗ skill_directories MISSING entry: $claudeSkills" -ForegroundColor Red
            Write-Host "  Current entries:"
            $config.skill_directories | ForEach-Object { Write-Host "    - $_" }
        }
    } catch {
        $issues.Add("Copilot: Failed to parse config.json: $_")
        Write-Host "  ✗ Failed to parse config.json: $_" -ForegroundColor Red
    }
}

# ---------------------------------------------------------------------------
# CHECK 3 — SKILL.md Agent Skills Spec compliance (name must match dir)
# ---------------------------------------------------------------------------
Write-Host "`n[CHECK 3] SKILL.md spec compliance" -ForegroundColor Cyan

if (-not (Test-Path $claudeSkills)) {
    $msg = ".claude/skills dir not found at $claudeSkills"
    $issues.Add($msg)
    Write-Host "  ✗ $msg" -ForegroundColor Red
} else {
    Get-ChildItem -Path $claudeSkills -Directory | ForEach-Object {
        $skillFile = Join-Path $_.FullName "SKILL.md"

        if (-not (Test-Path $skillFile)) {
            $issues.Add("SKILL.md compliance: Missing SKILL.md in $($_.Name)")
            Write-Host "  ✗ MISSING SKILL.md in $($_.Name)" -ForegroundColor Red
            return
        }

        $content = Get-Content $skillFile -Raw
        $match   = [regex]::Match($content, '(?m)^name:\s*(.+)$')

        if (-not $match.Success) {
            $issues.Add("SKILL.md compliance: No 'name:' field in $($_.Name)/SKILL.md")
            Write-Host "  ✗ $($_.Name) → no 'name:' field in SKILL.md" -ForegroundColor Red
            return
        }

        $frontmatterName = $match.Groups[1].Value.Trim()

        if ($frontmatterName -eq $_.Name) {
            Write-Host "  ✓ $($_.Name)" -ForegroundColor Green
        } else {
            $issues.Add("SKILL.md compliance: $($_.Name) → frontmatter name='$frontmatterName' (MISMATCH)")
            Write-Host "  ✗ $($_.Name) → frontmatter name='$frontmatterName' (MISMATCH)" -ForegroundColor Red
        }
    }
}

# ---------------------------------------------------------------------------
# Summary
# ---------------------------------------------------------------------------
Write-Host "`n=== Verification Summary ===" -ForegroundColor Cyan
if ($issues.Count -eq 0) {
    Write-Host "✓ All checks passed — multi-agent sharing is correctly configured." -ForegroundColor Green
    exit 0
} else {
    Write-Host "✗ $($issues.Count) issue(s) found:" -ForegroundColor Red
    $issues | ForEach-Object { Write-Host "  - $_" -ForegroundColor Red }
    Write-Host "`nRun scripts\setup-sharing.ps1 to fix configuration issues."
    exit 1
}
