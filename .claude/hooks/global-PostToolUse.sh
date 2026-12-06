#!/bin/bash
# User-level (~/.claude/settings.json) entry for the PostToolUse validator, installed by scripts/install-user.ps1.
# Runs the repo's PostToolUse.sh from the PFS home, only for files inside it, and only when the
# session is not already inside the PFS repo (there the project hook runs).
PFS_HOME="$(cd "$(dirname "$0")/../.." && pwd -W)"  # Git Bash: C:/Users/... (same form as the normalized file paths)
INPUT=$(cat)

PROJECT="${CLAUDE_PROJECT_DIR//\\//}"
shopt -s nocasematch
[[ "$PROJECT" == "$PFS_HOME" ]] && exit 0

FILE_PATH=$(printf '%s' "$INPUT" | jq -r '.tool_input.file_path // empty' 2>/dev/null)
FILE_PATH="${FILE_PATH//\\//}"
[[ "$FILE_PATH" == "$PFS_HOME"/* ]] || exit 0
shopt -u nocasematch

cd "$PFS_HOME" || exit 0
printf '%s\n' "$INPUT" | CLAUDE_PROJECT_DIR="$PFS_HOME" bash "$PFS_HOME/.claude/hooks/PostToolUse.sh"
