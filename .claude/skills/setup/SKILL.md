---
name: setup
description: Validate and configure system dependencies for the Plugin Freedom System
---

# /setup

Validates system dependencies required for JUCE plugin development and configures the environment.

## Behavior

When user runs `/setup` or `/setup --test=SCENARIO`, invoke the system-setup skill.

**Test Mode:**
If user provides `--test=SCENARIO`, pass the scenario to the skill.
Test mode uses mock data and makes no system changes. See [test-scenarios.md](../skills/system-setup/assets/test-scenarios.md) for available scenarios.

The skill will:
1. Detect current platform (macOS, Linux, Windows)
2. Check for required dependencies (Python, build tools, CMake, JUCE, pluginval)
3. Offer automated installation where possible or guide manual setup
4. Validate all installations are functional
5. Save configuration to `.claude/system-config.json`
6. Generate system report showing what was validated

## Preconditions

<preconditions>
  <required>None - this is the first command new users should run</required>

  <rationale>
    This command validates and installs system dependencies, so it cannot have dependency preconditions.
    Should be run BEFORE any plugin development commands (/dream, /plan, /implement).
  </rationale>
</preconditions>

## Output

Creates `.claude/system-config.json` with validated dependency paths. The actual values are **detected at runtime** by the setup flow based on the host platform.

**Template shape** (real values filled in by `/setup`):
```json
{
  "platform": "<detected-at-runtime: win32 | darwin | linux>",
  "juce_path": "<platform default: C:\\SDKs\\JUCE on Windows, /Applications/JUCE on macOS>",
  "cmake_path": "<absolute path to cmake binary>",
  "pluginval_path": "<absolute path to pluginval binary, or null if skipped>",
  "python_version": "<detected version string>",
  "validated_at": "<ISO-8601 timestamp>"
}
```

**Windows example** (typical first-run result on a Windows host):
```json
{
  "platform": "win32",
  "juce_path": "C:\\SDKs\\JUCE",
  "cmake_path": "C:\\Program Files\\CMake\\bin\\cmake.exe",
  "pluginval_path": "C:\\Tools\\pluginval.exe",
  "python_version": "3.11.5",
  "validated_at": "2025-11-11T10:30:00Z"
}
```

On macOS the same fields appear with `darwin` as the platform value and Unix-style absolute paths (e.g. `/Applications/JUCE` for JUCE, `/usr/local/bin/cmake` for CMake). The setup flow detects these at runtime — no manual editing of `system-config.json` is needed.

This file is gitignored and used by build scripts to locate dependencies.

## Windows Wrappers

On Windows, use the PowerShell entrypoints instead of the shell scripts:

- `scripts/build-plugin.ps1` delegates to `scripts/build-and-install.ps1`
- `scripts/session-start.ps1` runs session validation and cache cleanup
- `scripts/stop-hook.ps1` enforces the stop-hook stage check on Windows-safe PowerShell

The shell hooks in `.claude/hooks/` now dispatch to these wrappers automatically when they detect a Windows shell environment, so the Unix path remains unchanged.

