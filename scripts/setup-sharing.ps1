#Requires -Version 7
<#
.SYNOPSIS
  Shares .claude/ skills with Codex, Copilot, and Gemini CLI.
  Idempotent: safe to run multiple times. Detects installed tools dynamically.
  Preserves the Windows Junction-based sharing flow and exits cleanly on macOS
  with an explicit limitation notice.

.PARAMETER ProjectRoot
  Root of this project. Defaults to parent of scripts/ directory.

.PARAMETER UserHome
  User home directory. Defaults to $env:USERPROFILE.

.PARAMETER DryRun
  Print what would be done without making changes.
#>
param(
    [string]$ProjectRoot = (Resolve-Path "$PSScriptRoot\..").Path,
    [string]$UserHome    = $(if ($env:USERPROFILE) { $env:USERPROFILE } else { $HOME }),
    [switch]$DryRun
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Continue'

if (-not ($IsWindows -or $IsMacOS)) {
    throw 'setup-sharing.ps1 currently supports Windows and MacOS only.'
}

$script:IsWindowsHost = $IsWindows
$script:IsMacHost = $IsMacOS

# ─────────────────────────────────────────────────────────────────────────────
# Helper: create an NTFS junction unless DryRun
# ─────────────────────────────────────────────────────────────────────────────
function New-Junction {
    param([string]$LinkPath, [string]$Target)
    if ($DryRun) {
        Write-Host "[DryRun]  Would create junction: $LinkPath → $Target"
    } else {
        New-Item -ItemType Junction -Path $LinkPath -Target $Target | Out-Null
    }
}

# ─────────────────────────────────────────────────────────────────────────────
# Helper: test whether a path is an NTFS reparse point (junction)
# ─────────────────────────────────────────────────────────────────────────────
function Test-IsJunction {
    param([string]$Path)
    try {
        $item = Get-Item -Path $Path -Force -ErrorAction Stop
        return [bool]($item.Attributes -band [System.IO.FileAttributes]::ReparsePoint)
    } catch {
        return $false
    }
}

# ─────────────────────────────────────────────────────────────────────────────
# Helper: remove stale junctions in a target directory
# ─────────────────────────────────────────────────────────────────────────────
function Remove-StaleJunctions {
    param([string]$DirectoryPath)
    $subdirs = Get-ChildItem -Path $DirectoryPath -Directory -ErrorAction SilentlyContinue
    foreach ($item in $subdirs) {
        if (Test-IsJunction $item.FullName) {
            # Test if target's SKILL.md is still reachable
            $skillMd = Join-Path $item.FullName "SKILL.md"
            if (-not (Test-Path $skillMd -ErrorAction SilentlyContinue)) {
                if ($DryRun) {
                    Write-Host "[DryRun]  Would remove stale junction: $($item.Name)"
                } else {
                    Remove-Item -Path $item.FullName -Force -Recurse
                    Write-Host "[Codex] Removed stale junction: $($item.Name)"
                }
            }
        }
    }
}

# ─────────────────────────────────────────────────────────────────────────────
# Step 0 — Convert commands to skills (always runs first)
# ─────────────────────────────────────────────────────────────────────────────
Write-Host "`n=== Step 0: Convert commands to skills ===" -ForegroundColor Cyan
$converterScript = Join-Path $PSScriptRoot "Convert-CommandsToSkills.ps1"
if (Test-Path $converterScript) {
    & $converterScript -ClaudeRoot (Join-Path $ProjectRoot ".claude")
} else {
    Write-Warning "Convert-CommandsToSkills.ps1 not found — commands will not be available as skills"
}

if ($script:IsMacHost) {
    Write-Host "`n=== Platform note ===" -ForegroundColor Cyan
    Write-Warning "[MacOS] setup-sharing.ps1 does not attempt Windows Junction creation, Copilot config rewrites, or Gemini probing on macOS."
    Write-Host "[MacOS] The current sharing automation depends on Windows-specific Junction semantics and Windows config paths." -ForegroundColor Yellow
    Write-Host "[MacOS] Installer flow will continue without cross-tool sharing automation on this host." -ForegroundColor Yellow
    if ($DryRun) {
        Write-Host "[DryRun]  MacOS branch would stop here after printing the limitation notice."
    }

    Write-Host "`n=== Setup complete ===" -ForegroundColor Green
    if ($DryRun) { Write-Host "(DRY RUN — no changes written)" -ForegroundColor Yellow }
    Write-Host "MacOS note: rerun this script on Windows if you need Codex Junctions, Copilot config updates, or Gemini probing."
    return
}

# ─────────────────────────────────────────────────────────────────────────────
# Step 1 — CODEX (NTFS Junctions per-skill)
# ─────────────────────────────────────────────────────────────────────────────
Write-Host "`n=== Step 1: Codex (Windows Junctions) ===" -ForegroundColor Cyan
try {
    $codexRoot    = Join-Path $UserHome ".codex"
    $codexSkills  = Join-Path $codexRoot "skills"
    $claudeSkills = Join-Path $ProjectRoot ".claude\skills"

    if (-not (Test-Path $codexRoot)) {
        Write-Host "[Codex] Not detected at $codexRoot — skipping"
    } else {
        # Ensure ~/.codex/skills exists
        if (-not (Test-Path $codexSkills)) {
            if ($DryRun) {
                Write-Host "[DryRun]  Would create directory: $codexSkills"
            } else {
                New-Item -ItemType Directory -Path $codexSkills -Force | Out-Null
                Write-Host "[Codex] Created directory: $codexSkills"
            }
        }

        # Stale junction cleanup
        Remove-StaleJunctions -DirectoryPath $codexSkills

        # Create new junctions for each project skill
        $projectSkills = Get-ChildItem -Path $claudeSkills -Directory -ErrorAction SilentlyContinue
        foreach ($skill in $projectSkills) {
            $linkPath = Join-Path $codexSkills $skill.Name

            if (Test-Path $linkPath) {
                if (Test-IsJunction $linkPath) {
                    Write-Host "[Codex] Already linked: $($skill.Name) (skip)"
                } else {
                    Write-Host "[Codex] WARNING: Real directory exists at $linkPath — remove manually to replace with junction"
                }
            } else {
                # Validate target exists before creating junction
                if (-not (Test-Path $skill.FullName)) {
                    Write-Error "[Codex] ERROR: target does not exist: $($skill.FullName)"
                    continue
                }
                New-Junction -LinkPath $linkPath -Target $skill.FullName
                Write-Host "[Codex] Junction created: $($skill.Name) → $($skill.FullName)"
            }
        }
    }
} catch {
    Write-Warning "[Codex] Unexpected error in Step 1: $_"
}

# ─────────────────────────────────────────────────────────────────────────────
# Step 1b — CODEX agents (file copy — Windows junctions are directory-only)
# ─────────────────────────────────────────────────────────────────────────────
Write-Host "`n=== Step 1b: Codex Agents ===" -ForegroundColor Cyan
try {
    $codexRoot    = Join-Path $UserHome ".codex"
    $codexAgents  = Join-Path $codexRoot "agents"
    $claudeAgents = Join-Path $ProjectRoot ".claude\agents"

    if (-not (Test-Path $codexRoot)) {
        Write-Host "[Codex] Not detected at $codexRoot — skipping agents"
    } elseif (-not (Test-Path $claudeAgents)) {
        Write-Host "[Codex] No .claude/agents/ dir found — skipping agents"
    } else {
        # Ensure ~/.codex/agents exists
        if (-not (Test-Path $codexAgents)) {
            if ($DryRun) {
                Write-Host "[DryRun]  Would create directory: $codexAgents"
            } else {
                New-Item -ItemType Directory -Path $codexAgents -Force | Out-Null
                Write-Host "[Codex] Created directory: $codexAgents"
            }
        }

        # Note: Windows NTFS junctions are directory-only; agent .md files are copied
        Write-Host "[Codex] Note: agent files are COPIES (not junctions) — re-run setup-sharing.ps1 after editing .claude/agents/ files to sync."

        # Copy each agent .md file
        $agentFiles = Get-ChildItem -Path $claudeAgents -File -Filter "*.md" -ErrorAction SilentlyContinue
        foreach ($agent in $agentFiles) {
            $destPath = Join-Path $codexAgents $agent.Name
            if (Test-Path $destPath) {
                Write-Host "[Codex] Agent already exists: $($agent.Name) (skip)"
            } else {
                if ($DryRun) {
                    Write-Host "[DryRun]  Would copy agent: $($agent.Name) → $destPath"
                } else {
                    Copy-Item -Path $agent.FullName -Destination $destPath
                    Write-Host "[Codex] Agent copied: $($agent.Name)"
                }
            }
        }
    }
} catch {
    Write-Warning "[Codex] Unexpected error in Step 1b: $_"
}

# ─────────────────────────────────────────────────────────────────────────────
# Step 2 — COPILOT (config skill_directories update)
# ─────────────────────────────────────────────────────────────────────────────
Write-Host "`n=== Step 2: Copilot ===" -ForegroundColor Cyan
try {
    $copilotConfig = Join-Path $UserHome ".copilot\config.json"
    $claudeSkills  = Join-Path $ProjectRoot ".claude\skills"

    if (-not (Test-Path $copilotConfig)) {
        Write-Host "[Copilot] config.json not found at $copilotConfig — skipping"
    } else {
        $config = Get-Content $copilotConfig -Raw | ConvertFrom-Json

        # Add skill_directories property if missing
        if ($null -eq $config.PSObject.Properties['skill_directories']) {
            $config | Add-Member -NotePropertyName 'skill_directories' -NotePropertyValue @() -Force
        }

        # Coerce to array (may be a single string after JSON parse)
        $existing = @($config.skill_directories)

        if ($existing -contains $claudeSkills) {
            Write-Host "[Copilot] Already configured — skill path present (no change)"
        } else {
            $config.skill_directories = $existing + $claudeSkills
            if ($DryRun) {
                Write-Host "[DryRun]  Would add '$claudeSkills' to skill_directories in $copilotConfig"
            } else {
                $config | ConvertTo-Json -Depth 10 | Set-Content $copilotConfig -Encoding UTF8
                Write-Host "[Copilot] Added $claudeSkills to skill_directories"
            }
            Write-Host "[Copilot]   Restart VS Code / Copilot to reload skills."
        }
    }
} catch {
    Write-Warning "[Copilot] Unexpected error in Step 2: $_"
}

# ─────────────────────────────────────────────────────────────────────────────
# Step 3 — GEMINI (probe and configure)
# ─────────────────────────────────────────────────────────────────────────────
Write-Host "`n=== Step 3: Gemini ===" -ForegroundColor Cyan
try {
    $geminiGlobalDir = Join-Path $UserHome ".gemini"
    $geminiCmd       = Get-Command gemini -ErrorAction SilentlyContinue
    $geminiFound     = (Test-Path $geminiGlobalDir) -or ($null -ne $geminiCmd)

    if (-not $geminiFound) {
        Write-Host "[Gemini] Not detected (no ~/.gemini/ dir and 'gemini' not in PATH) — skipping"
        Write-Host "[Gemini] After installing Gemini CLI, rerun this script."
    } else {
        $geminiSource = if ($geminiCmd) { $geminiCmd.Source } else { "(via ~/.gemini dir)" }
        Write-Host "[Gemini] Detected: $geminiSource"

        $geminiProject = Join-Path $ProjectRoot ".gemini"
        if (Test-Path $geminiProject) {
            Write-Host "[Gemini] Project .gemini/ already exists (skipped)"
        } else {
            $instructionsFile = Join-Path $geminiProject "instructions.md"
            $claudeSkills     = Join-Path $ProjectRoot ".claude\skills"
            $claudeAgents     = Join-Path $ProjectRoot ".claude\agents"

            $instructionsContent = @"
# Plugin Freedom System — Gemini CLI Instructions
#
# NOTE: This file's format is UNVERIFIED.
# Gemini CLI config schema/location needs confirmation at runtime.
# Run: gemini --help | Select-String -Pattern "config|instruction|system|context"
# to find the correct config mechanism.
#
# Project skills are in: $claudeSkills
# Project agents are in: $claudeAgents
#
# Once config format is confirmed, populate this file or its equivalent
# with agent behavioral context from .claude/agents/*.md
#
# Detected: $geminiSource
"@
            if ($DryRun) {
                Write-Host "[DryRun]  Would create .gemini/instructions.md"
            } else {
                New-Item -ItemType Directory -Path $geminiProject -Force | Out-Null
                Set-Content -Path $instructionsFile -Value $instructionsContent -Encoding UTF8
                Write-Host "[Gemini] Created placeholder at .gemini/instructions.md"
            }
            Write-Host "[Gemini]   Verify config format — see instructions.md header."
        }
    }
} catch {
    Write-Warning "[Gemini] Unexpected error in Step 3: $_"
}

# ─────────────────────────────────────────────────────────────────────────────
# Final summary
# ─────────────────────────────────────────────────────────────────────────────
Write-Host "`n=== Setup complete ===" -ForegroundColor Green
if ($DryRun) { Write-Host "(DRY RUN — no changes written)" -ForegroundColor Yellow }
Write-Host "Run: pwsh -File scripts\verify-multi-agent-sharing.ps1"
