# Plugin Freedom System - platform rules

Most skills, agents and commands in `.claude/` were written for macOS. On **Windows** (shell reports
`MINGW`/`MSYS`, paths start with `C:\`), these rules override any macOS instruction you read there.

## Windows overrides

| macOS instruction | Do this on Windows |
|---|---|
| `./scripts/build-and-install.sh <Plugin> [flags]` | Same command works: under Git Bash it runs `scripts/build-and-install.ps1` (same flags, plus `-Vst3InstallDir <dir>`) |
| Formats VST3 + AU (+ Standalone) | **VST3 + Standalone only.** AU and `.component` do not exist on Windows: skip every AU step, path and check |
| `~/Library/Audio/Plug-Ins/VST3/` | `C:\Program Files\Common Files\VST3\` (default; writable on this machine). No-admin alternative: add `--user` to the build command (`%LOCALAPPDATA%\Programs\Common\VST3\`). CLAP (when clap-juce-extensions is installed) goes to `...\Common Files\CLAP\` |
| `~/Library/Audio/Plug-Ins/Components/` | Nothing (no AU) |
| `/Applications/JUCE` | `C:\SDKs\JUCE` (JUCE 8.0.17). Never touch `%USERPROFILE%\JUCE` (JUCE 9, used by other projects) |
| Xcode / `xcode-select` / `xcodebuild` | Visual Studio 2022 (MSVC), generator `"Visual Studio 17 2022" -A x64` |
| `codesign` (sign / verify) | Skip. Unsigned VST3 load fine on Windows |
| `.pkg`, `pkgbuild`, `productbuild` | `pwsh -File scripts/package-windows.ps1 <Plugin>`: Inno Setup `Setup.exe` + `.zip` in `plugins/<Plugin>/dist/` |
| `brew install X` | `winget install <id>` (jq: `jqlang.jq`, CMake: `Kitware.CMake`) |
| `/Applications/pluginval.app/...` | `pluginval` on PATH (`C:\SDKs\pluginval\pluginval.exe`) |
| Logic Pro / AU cache, `killall AudioComponentRegistrar` | Skip. VST3 hosts rescan on restart; Ableton cache is cleared by the build script |
| `/tmp/...` in plugin C++ code | `juce::File::getSpecialLocation(juce::File::tempDirectory)` |
| `open -a`, `osascript`, `stat -f`, `sed -i ''` | Not available: use PowerShell (`Start-Process`, `Get-Item`) or GNU `sed -i` |

## Windows build facts

- Build output: `build/plugins/<Plugin>/<Plugin>_artefacts/Release/VST3/<ProductName>.vst3`
  (and `.../Release/Standalone/<ProductName>.exe`). Build directory is `build/` at the repo root.
- Standalone target: `cmake --build build --config Release --target <Plugin>_Standalone`.
- Validate: `pluginval --strictness-level 5 --validate "<path>.vst3"` (add `--skip-gui-tests` only if
  no desktop session is available). Use level 10 for the final Stage 4 run.
- WebView UIs need `NEEDS_WEBVIEW2 TRUE`, `JUCE_USE_WIN_WEBVIEW2=1` and `Backend::webview2`:
  see `troubleshooting/patterns/juce8-critical-patterns.md` #23. The PostToolUse hook blocks if missing.
- The WebView2 SDK is a NuGet package: `pwsh -File scripts/setup-windows.ps1 -InstallWebView2`.
- Hooks run under Git Bash (`bash` must be on PATH; needs `jq` and `python3`).
- Test host: JUCE AudioPluginHost at
  `C:\SDKs\JUCE\extras\AudioPluginHost\Builds\VisualStudio2022\x64\Release\App\AudioPluginHost.exe`.
  Loading a plugin and listening to it is the user's job: ask them, never claim it was done.
