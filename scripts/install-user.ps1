<#
.SYNOPSIS
    Installs the Plugin Freedom System into the user's Claude Code (~/.claude), so /dream, /implement,
    /improve... work from any folder. The work itself always happens in this repo (the "PFS home").
.DESCRIPTION
    - ~/.claude/skills/<skill>  : a junction per skill to .claude/skills/<skill> (stays in sync with the repo)
    - ~/.claude/agents, commands: junctions to .claude/agents and .claude/commands (only if they do not exist yet)
    - ~/.claude/CLAUDE.md       : a marked block telling Claude to run PFS work in this repo
    - ~/.claude/settings.json   : PYTHONUTF8=1 and a PostToolUse hook that validates files inside this repo
    Re-run any time; -Uninstall removes exactly what it added. Junctions need no admin rights.
.EXAMPLE
    pwsh -File scripts/install-user.ps1
    pwsh -File scripts/install-user.ps1 -Uninstall
#>
[CmdletBinding()]
param([switch] $Uninstall)
$ErrorActionPreference = 'Stop'

$pfs = Split-Path -Parent $PSScriptRoot
$claude = Join-Path $HOME '.claude'
$begin = '<!-- pfs-windows:begin -->'
$end = '<!-- pfs-windows:end -->'
$hookCmd = "bash `"$($pfs.Replace('\', '/'))/.claude/hooks/global-PostToolUse.sh`""

function Test-OurJunction([string] $Path, [string] $Target) {
    $item = Get-Item -LiteralPath $Path -Force -ErrorAction SilentlyContinue
    $item -and $item.LinkType -eq 'Junction' -and ($item.Target | Select-Object -First 1) -eq $Target
}

function Set-Junction([string] $Path, [string] $Target) {
    if (Test-OurJunction $Path $Target) { return 'kept' }
    if (Test-Path -LiteralPath $Path) { Write-Warning "Skipped $Path : it already exists and is not ours"; return 'skipped' }
    New-Item -ItemType Junction -Path $Path -Target $Target | Out-Null
    'linked'
}

function Remove-Junction([string] $Path, [string] $Target) {
    # Removing a junction never touches the files it points to
    if (Test-OurJunction $Path $Target) { (Get-Item -LiteralPath $Path -Force).Delete(); 'removed' }
}

# --- links -----------------------------------------------------------------------------------------
New-Item -ItemType Directory -Force (Join-Path $claude 'skills') | Out-Null
$links = @(Get-ChildItem (Join-Path $pfs '.claude/skills') -Directory | ForEach-Object {
    @{ Path = Join-Path $claude "skills/$($_.Name)"; Target = $_.FullName } })
$links += @{ Path = Join-Path $claude 'agents'; Target = Join-Path $pfs '.claude\agents' }
$links += @{ Path = Join-Path $claude 'commands'; Target = Join-Path $pfs '.claude\commands' }
foreach ($l in $links) {
    $r = if ($Uninstall) { Remove-Junction $l.Path $l.Target } else { Set-Junction $l.Path $l.Target }
    if ($r) { "{0,-8} {1}" -f $r, $l.Path }
}

# --- CLAUDE.md block -------------------------------------------------------------------------------
$md = Join-Path $claude 'CLAUDE.md'
$text = if (Test-Path $md) { Get-Content -Raw $md } else { '' }
$text = [regex]::Replace($text, "(\r?\n)*$([regex]::Escape($begin))[\s\S]*?$([regex]::Escape($end))", '')
if (-not $Uninstall) {
    $text = $text.TrimEnd() + @"


$begin
# Plugin Freedom System (installed by pfs-windows/scripts/install-user.ps1)
The PFS skills, agents and commands (/dream, /plan, /implement, /improve, /test, /install-plugin,
/package, /uninstall, /destroy, /continue, /pfs...) work on ONE repo, the PFS home:
``$pfs``
- Before any PFS work, read ``$pfs\CLAUDE.md`` (Windows rules) and follow it.
- Every relative path in PFS skills, agents and commands (plugins/, PLUGINS.md, scripts/, troubleshooting/,
  logs/, backups/, .claude/...) means that folder: in Bash ``cd`` there first; with Read/Write/Edit use the
  absolute path under it. Pass the same rule to every subagent you dispatch.
- Commit PFS changes in that repo (branch ``windows-port``), never in the folder Claude was opened in.
$end
"@
}
Set-Content -LiteralPath $md -Value ($text.TrimStart() + "`n") -NoNewline -Encoding utf8
"{0,-8} {1}" -f $(if ($Uninstall) { 'cleaned' } else { 'updated' }), $md

# --- settings.json ---------------------------------------------------------------------------------
$settingsPath = Join-Path $claude 'settings.json'
$s = if (Test-Path $settingsPath) { Get-Content -Raw $settingsPath | ConvertFrom-Json -AsHashtable } else { [ordered]@{} }
Copy-Item $settingsPath "$settingsPath.bak-pfs" -ErrorAction SilentlyContinue
if (-not $s.Contains('hooks')) { $s.hooks = [ordered]@{} }
$post = @($s.hooks.PostToolUse | Where-Object { $_ -and -not ($_.hooks | Where-Object command -like '*global-PostToolUse.sh*') })
if ($Uninstall) {
    if ($s.Contains('env') -and $s.env.PYTHONUTF8 -eq '1' -and $s.env.Contains('PFS_ADDED_PYTHONUTF8')) {
        $s.env.Remove('PYTHONUTF8'); $s.env.Remove('PFS_ADDED_PYTHONUTF8')
        if ($s.env.Count -eq 0) { $s.Remove('env') }
    }
}
else {
    $post += [ordered]@{ matcher = 'Write|Edit'; hooks = @([ordered]@{ type = 'command'; command = $hookCmd; timeout = 5 }) }
    if (-not $s.Contains('env')) { $s.env = [ordered]@{} }
    if (-not $s.env.Contains('PYTHONUTF8')) { $s.env.PYTHONUTF8 = '1'; $s.env.PFS_ADDED_PYTHONUTF8 = '1' }
}
if ($post.Count) { $s.hooks.PostToolUse = $post } else { $s.hooks.Remove('PostToolUse') }
$s | ConvertTo-Json -Depth 64 | Set-Content -LiteralPath $settingsPath -Encoding utf8
"{0,-8} {1} (backup: settings.json.bak-pfs)" -f 'updated', $settingsPath

if (-not $Uninstall) { "`nDone. Restart Claude Code; then /pfs, /dream... work from any folder and build in $pfs" }
