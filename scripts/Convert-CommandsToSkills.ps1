#Requires -Version 7
<#
.SYNOPSIS
  Converts .claude/commands/*.md files into skills format (.claude/skills/<name>/SKILL.md).
  Idempotent: safe to run multiple times. Skips commands already converted.

.PARAMETER ClaudeRoot
  Path to the .claude directory. Defaults to <ProjectRoot>/.claude.

.PARAMETER Force
  Overwrite existing SKILL.md files even if they already exist.
#>
param(
    [string]$ClaudeRoot = (Resolve-Path "$PSScriptRoot\..\.claude").Path,
    [switch]$Force
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$created = 0
$skipped = 0
$errors  = 0

# Step 1 — Verify commands directory exists
$commandsDir = Join-Path $ClaudeRoot "commands"
if (-not (Test-Path $commandsDir)) {
    Write-Error "[Convert] ERROR: commands directory not found at '$commandsDir'"
    exit 1
}

# Step 2 — Ensure skills directory exists
$skillsDir = Join-Path $ClaudeRoot "skills"
if (-not (Test-Path $skillsDir)) {
    New-Item -ItemType Directory -Path $skillsDir -Force | Out-Null
    Write-Host "[Convert] Created skills directory: $skillsDir"
}

# Step 3 — Process each command .md file
$commandFiles = Get-ChildItem -Path $commandsDir -Filter "*.md" -File

foreach ($file in $commandFiles) {
    try {
        # Read file content verbatim
        $content = Get-Content -Path $file.FullName -Raw

        # Extract name: from YAML frontmatter (between first --- pair)
        $skillName = $null
        if ($content -match '(?s)^---\s*\r?\n(.+?)\r?\n---') {
            $frontmatter = $Matches[1]
            if ($frontmatter -match '(?m)^name:\s*(.+)$') {
                $skillName = $Matches[1].Trim()
            }
        }

        # Fallback: use filename without extension
        if ([string]::IsNullOrWhiteSpace($skillName)) {
            $skillName = [System.IO.Path]::GetFileNameWithoutExtension($file.Name)
            Write-Host "[Convert] No 'name:' found in '$($file.Name)' — using filename: $skillName"
        }

        $skillDir  = Join-Path $skillsDir $skillName
        $skillFile = Join-Path $skillDir "SKILL.md"

        # Skip if exists and not -Force
        if ((Test-Path $skillFile) -and -not $Force) {
            Write-Host "[Convert] Skipped (exists): $skillName"
            $skipped++
            continue
        }

        # Create skill directory if needed
        if (-not (Test-Path $skillDir)) {
            New-Item -ItemType Directory -Path $skillDir -Force | Out-Null
        }

        # Write verbatim content to SKILL.md
        Set-Content -Path $skillFile -Value $content -Encoding UTF8 -NoNewline:$false

        # Validate: re-parse name from written file
        $writtenContent = Get-Content -Path $skillFile -Raw
        $parsedName = $null
        if ($writtenContent -match '(?s)^---\s*\r?\n(.+?)\r?\n---') {
            $fm = $Matches[1]
            if ($fm -match '(?m)^name:\s*(.+)$') {
                $parsedName = $Matches[1].Trim()
            }
        }

        if ($parsedName -and $parsedName -ne $skillName) {
            Write-Warning "[Convert] WARNING: name mismatch in $skillName — frontmatter says '$parsedName'"
        }

        Write-Host "[Convert] Created skill: $skillName"
        $created++

    } catch {
        Write-Host "[Convert] ERROR processing '$($file.Name)': $_" -ForegroundColor Red
        $errors++
    }
}

# Step 4 — Summary
Write-Host "[Convert] Done — Created: $created, Skipped: $skipped, Errors: $errors"

# Step 5 — Exit code
if ($errors -gt 0) { exit 1 }
exit 0
