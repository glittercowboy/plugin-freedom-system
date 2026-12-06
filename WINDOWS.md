# Plugin Freedom System on Windows

This fork (branch `windows-port`) runs the system on Windows 10/11 x64. It builds **VST3 and
Standalone** plugins (AU is macOS-only). It reuses the useful parts of
[PR #4](https://github.com/glittercowboy/plugin-freedom-system/pull/4) and fixes what that PR left open.

## Requirements

| Tool | How to get it |
|---|---|
| Visual Studio 2022 or 2026 with "Desktop development with C++" | Visual Studio Installer |
| CMake 3.22+ | `winget install Kitware.CMake` |
| JUCE 8.0.x at `C:\SDKs\JUCE` | `git clone --branch 8.0.17-security --depth 1 https://github.com/juce-framework/JUCE.git C:\SDKs\JUCE` |
| Git for Windows (Git Bash) + PowerShell 7 | `winget install Git.Git Microsoft.PowerShell` |
| Python 3 and jq | `winget install Python.Python.3.13 jqlang.jq` |
| pluginval | Release zip from github.com/Tracktion/pluginval, folder added to PATH |
| WebView2 SDK (NuGet) | `pwsh -File scripts/setup-windows.ps1 -InstallWebView2` |
| Optional: clap-juce-extensions (CLAP format) | `git clone --recursive https://github.com/free-audio/clap-juce-extensions C:\SDKs\clap-juce-extensions` |
| Optional: Inno Setup 6 (installers) | `winget install JRSoftware.InnoSetup` |

Then open Claude Code in this folder and run `/setup`.

To use the PFS commands from **any** folder, install them into your user Claude Code once
(junctions to this repo, a marked block in `~/.claude/CLAUDE.md`, a validation hook in
`~/.claude/settings.json`; the work still happens in this repo). Restart Claude Code afterwards.

```powershell
pwsh -File scripts/install-user.ps1        # -Uninstall removes it again
```

## Quick check

```powershell
pwsh -File scripts/setup-windows.ps1 -InstallWebView2
bash scripts/build-and-install.sh GainKnob
pluginval --strictness-level 5 --validate "C:\Program Files\Common Files\VST3\GainKnob.vst3"
```

## What changed compared with upstream

| Area | Change |
|---|---|
| Build | `CMakeLists.txt` picks `JUCE_PATH` per platform; `scripts/build-and-install.sh` hands over to `build-and-install.ps1` under Git Bash |
| Install | VST3 to `C:\Program Files\Common Files\VST3` (write access is tested, not assumed). Without admin rights: `--user` installs to `%LOCALAPPDATA%\Programs\Common\VST3` (and `\CLAP`) |
| Hooks | Run with `bash "<path>"`; `PYTHONUTF8=1` (validators crashed with cp1252); Windows paths normalized in PostToolUse; SessionStart checks VS2022, JUCE and WebView2 |
| WebView UI | `NEEDS_WEBVIEW2 TRUE`, `JUCE_USE_WIN_WEBVIEW2=1` and `Backend::webview2` in every template; validator rules block code without them |
| Instructions | Root `CLAUDE.md` maps every macOS step to Windows; callouts in the skills that run commands |
| Packaging | `scripts/package-windows.ps1 <Plugin>`: Inno Setup installer (all users or only me) + `.zip`, in `plugins/<Plugin>/dist/` |
| CLAP | If clap-juce-extensions is found, every plugin also gets a `<Plugin>_CLAP` target; the build script builds and installs it |
| Generators | Presets `windows-vs2022` (default, `build/`), `windows-vs2026`, `windows-ninja-release` and `windows-juce9`; `build-and-install.ps1 --preset <name>` |
| CI | `.github/workflows/windows-build.yml`: builds GainKnob (WebView UI, VST3 + CLAP) and runs pluginval 5 on `windows-latest` |

## Not included from PR #4

`.planning/`, `plugins/HarmInt` (it cannot configure: `PluginEditor.cpp` is missing), the 37 generated
`.claude/skills` copies, multi-agent sharing scripts, the `install.ps1` wizard and the PowerShell copies of
the hooks (the bash hooks run under Git Bash instead).

## Follow upstream

```powershell
git fetch up            # https://github.com/glittercowboy/plugin-freedom-system
git log --oneline windows-port..up/main
git rebase up/main      # on windows-port, when there is something new
```

## Known limits

- The plugins already in `plugins/` were written for macOS. Each WebView plugin needs the WebView2 recipe
  (`troubleshooting/patterns/juce8-critical-patterns.md` #23) before it builds on Windows. GainKnob already has it.
- Loading a plugin in a DAW and listening to it is a manual step.
