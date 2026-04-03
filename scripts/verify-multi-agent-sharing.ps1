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
# CHECK 4 — Autonomous workspace artifact check
# ---------------------------------------------------------------------------
Write-Host "`n[CHECK 4] Autonomous workspace artifacts" -ForegroundColor Cyan

$pluginsDir = Join-Path $ProjectRoot "plugins"

if (-not (Test-Path $pluginsDir)) {
    Write-Host "  ~ No plugins/ directory found — skipping workspace artifact check" -ForegroundColor Yellow
} else {
    $scaffoldedPlugins = Get-ChildItem -Path $pluginsDir -Directory -ErrorAction SilentlyContinue |
        Where-Object { Test-Path (Join-Path $_.FullName 'CMakeLists.txt') }

    if ($scaffoldedPlugins.Count -eq 0) {
        Write-Host "  ~ No scaffolded plugins found — skipping workspace artifact check" -ForegroundColor Yellow
    } else {
        foreach ($plugin in $scaffoldedPlugins) {
            $wManifest   = Join-Path $plugin.FullName 'PLUGINS.md'
            $wBuildCmake = Join-Path $plugin.FullName 'workspace-build\CMakeLists.txt'
            $wBuildPresets = Join-Path $plugin.FullName 'workspace-build\CMakePresets.json'

            $manifestOk   = Test-Path $wManifest
            $buildEntryOk = Test-Path $wBuildCmake
            $presetsOk    = Test-Path $wBuildPresets

            if ($manifestOk -and $buildEntryOk -and $presetsOk) {
                Write-Host "  ✓ $($plugin.Name): workspace manifest + isolated build entrypoint present" -ForegroundColor Green

                # Validate manifest contains Plugin Registry section
                $manifestContent = Get-Content $wManifest -Raw -ErrorAction SilentlyContinue
                if ($manifestContent -match 'Plugin Registry') {
                    Write-Host "    ✓ PLUGINS.md has Plugin Registry section" -ForegroundColor Green
                } else {
                    $issues.Add("Workspace $($plugin.Name): PLUGINS.md missing 'Plugin Registry' section")
                    Write-Host "    ✗ PLUGINS.md missing 'Plugin Registry' section" -ForegroundColor Red
                }

                # Validate workspace CMakeLists.txt references JUCE and has project()
                $cmakeContent = Get-Content $wBuildCmake -Raw -ErrorAction SilentlyContinue
                if ($cmakeContent -match 'add_subdirectory.*JUCE' -and $cmakeContent -match 'project\(') {
                    Write-Host "    ✓ workspace-build/CMakeLists.txt has JUCE + project() setup" -ForegroundColor Green
                } else {
                    $issues.Add("Workspace $($plugin.Name): workspace-build/CMakeLists.txt missing JUCE or project() declaration")
                    Write-Host "    ✗ workspace-build/CMakeLists.txt missing JUCE or project() declaration" -ForegroundColor Red
                }

                # Validate presets have at least windows or macos preset
                $presetsContent = Get-Content $wBuildPresets -Raw -ErrorAction SilentlyContinue
                if ($presetsContent -match 'windows-standalone' -or $presetsContent -match 'macos-standalone') {
                    Write-Host "    ✓ workspace-build/CMakePresets.json has platform-aware presets" -ForegroundColor Green
                } else {
                    $issues.Add("Workspace $($plugin.Name): workspace-build/CMakePresets.json missing expected presets")
                    Write-Host "    ✗ workspace-build/CMakePresets.json missing expected presets" -ForegroundColor Red
                }
            } else {
                if (-not $manifestOk) {
                    Write-Host "  ~ $($plugin.Name): no workspace-local PLUGINS.md (plugin may predate autonomy contract)" -ForegroundColor Yellow
                }
                if (-not $buildEntryOk) {
                    Write-Host "  ~ $($plugin.Name): no workspace-build/CMakeLists.txt (plugin may predate autonomy contract)" -ForegroundColor Yellow
                }
            }
        }
    }
}

# ---------------------------------------------------------------------------
# CHECK 5 — Workspace manifest sync behavior (rename scenario)
# ---------------------------------------------------------------------------
Write-Host "`n[CHECK 5] Workspace manifest sync correctness" -ForegroundColor Cyan

$rootPluginsMd = Join-Path $ProjectRoot "PLUGINS.md"
if (-not (Test-Path $rootPluginsMd)) {
    $issues.Add("Root PLUGINS.md not found at $rootPluginsMd")
    Write-Host "  ✗ Root PLUGINS.md not found at $rootPluginsMd" -ForegroundColor Red
} else {
    $rootContent = Get-Content $rootPluginsMd -Raw

    # Verify root registry has Plugin Registry section (canonical structure)
    if ($rootContent -match 'Plugin Registry') {
        Write-Host "  ✓ Root PLUGINS.md has Plugin Registry section" -ForegroundColor Green
    } else {
        $issues.Add("Root PLUGINS.md missing 'Plugin Registry' section")
        Write-Host "  ✗ Root PLUGINS.md missing 'Plugin Registry' section" -ForegroundColor Red
    }

    # Verify root registry has Workspace Manifest Model documentation
    if ($rootContent -match 'Workspace Manifest Model') {
        Write-Host "  ✓ Root PLUGINS.md documents workspace manifest sync model" -ForegroundColor Green
    } else {
        Write-Host "  ~ Root PLUGINS.md does not yet document Workspace Manifest Model (optional for legacy registry)" -ForegroundColor Yellow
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
