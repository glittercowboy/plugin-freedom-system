#!/bin/bash
# Stop - Stage completion enforcement

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/../.." && pwd)"

is_windows_shell() {
  case "${OSTYPE:-}" in
    msys*|cygwin*|win32*) return 0 ;;
  esac

  case "$(uname -s 2>/dev/null)" in
    MINGW*|MSYS*|CYGWIN*|Windows_NT) return 0 ;;
  esac

  return 1
}

if is_windows_shell; then
  if command -v pwsh >/dev/null 2>&1; then
    exec pwsh -NoProfile -File "${REPO_ROOT}/scripts/stop-hook.ps1"
  fi

  echo "ERROR: pwsh not found. Install PowerShell 7 and retry the stop hook." >&2
  exit 1
fi

# Check if workflow in progress
PLUGIN_STATUS=$(grep "🚧" PLUGINS.md | head -1)
if [ -z "$PLUGIN_STATUS" ]; then
  echo "No workflow in progress, skipping"
  exit 0
fi

# Extract plugin name and stage
PLUGIN_NAME=$(echo "$PLUGIN_STATUS" | grep -oP '### \K\w+')
CURRENT_STAGE=$(echo "$PLUGIN_STATUS" | grep -oP 'Stage \K\d+')

# Verify stage committed
LAST_COMMIT=$(git log -1 --format="%s")
if [[ ! "$LAST_COMMIT" =~ "Stage $CURRENT_STAGE" ]]; then
  echo "⚠️ Warning: Stage $CURRENT_STAGE not committed"
  echo "Expected commit for Stage $CURRENT_STAGE, found: $LAST_COMMIT"
  exit 1  # Block if stage not properly committed
fi

echo "Stage $CURRENT_STAGE properly committed"
exit 0
