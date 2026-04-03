# PLUGIN REGISTRY

## State Legend

- **💡 Ideated** - Creative brief exists, no implementation
- **💡 Ideated (Draft Params)** - Creative brief + draft parameters, ready for parallel workflow
- **🚧 Stage N** - In development (specific stage number)
- **✅ Working** - Completed Stage 6, not installed
- **📦 Installed** - Deployed to system folders
- **🐛 Has Issues** - Known problems (combines with other states)
- **🗑️ Archived** - Deprecated

## State Machine Rules

- If status is 🚧: ONLY plugin-workflow can modify (use `/continue` to resume)
- plugin-improve blocks if status is 🚧 (must complete workflow first)

## Build Management

- All plugin builds managed by `build-automation` skill
- Build logs: `logs\[PluginName]\build_TIMESTAMP.log` (Windows) / `logs/[PluginName]/build_TIMESTAMP.log` (macOS)
- Installed plugins (Windows): `%ProgramFiles%\Common Files\VST3\`
- Installed plugins (macOS): `~/Library/Audio/Plug-Ins/VST3/` and `~/Library/Audio/Plug-Ins/Components/`

## Workspace Manifest Model

Each scaffolded plugin workspace (`plugins/<PluginName>/`) contains a **workspace-local copy** of `PLUGINS.md`.

This copy is generated (not hardlinked) by `scripts/install.ps1` and carries:
- Plugin entry with creation date, source platform, and description
- Sync instructions back to this root registry

**Sync semantics:**

| | File | Description |
|---|---|---|
| **Canonical registry** | `<repo-root>/PLUGINS.md` | This file — all plugins, all states |
| **Workspace copy** | `plugins/<PluginName>/PLUGINS.md` | Generated local view for autonomous workspace |

**Refresh after rename/move:**

1. Edit the `Plugin Path` column in the workspace-local copy
2. Edit the corresponding row in this root registry  
3. Re-run `pwsh -File scripts\install.ps1 -PluginName <name>` to regenerate the workspace copy

**Isolated workspace builds:**

Each plugin workspace also contains `workspace-build/` with a standalone `CMakeLists.txt` and `CMakePresets.json`.  
Use these to configure and build the plugin outside the repository root:

```powershell
# Stage workspace to a temp directory, then:
cd workspace-build
cmake --preset windows-standalone   # Windows Visual Studio 2022
cmake --preset macos-standalone     # macOS Xcode
```

## Plugin Registry

| Plugin Name | Status | Version | Type | Last Updated |
|-------------|--------|---------|------|--------------|
| GainKnob | 📦 Installed | 1.2.3 | Audio Effect (Utility) | 2025-11-10 |
| TapeAge | 📦 Installed | 1.1.1 | Audio Effect | 2025-11-15 |
| ClapMachine | 💡 Ideated | - | - | 2025-11-10 |
| DriveVerb | 📦 Installed | 1.0.2 | Audio Effect (Reverb) | 2025-11-12 |
| FlutterVerb | 📦 Installed | 1.0.3 | Audio Effect (Reverb) | 2025-11-12 |
| LushVerb | 💡 Ideated | - | Audio Effect (Reverb) | 2025-11-12 |
| OrganicHats | 📦 Installed | 1.0.0 | Synth (Instrument) | 2025-11-12 |
| DrumRoulette | 📦 Installed | 1.0.0 | Instrument (Drum Sampler) | 2025-11-12 |
| Scatter | ✅ Working | 1.0.0 | Audio Effect (Granular Delay) | 2025-11-14 |
| AutoClip | 📦 Installed | 1.0.1 | Audio Effect (Hard Clipper) | 2025-11-15 |
| MinimalKick | 🚧 Stage 5 | - | Synth | 2025-11-13 |
| Drum808 | 📦 Installed | 1.0.0 | Synth (Drum Instrument) | 2025-11-13 |
| LushPad | 📦 Installed | 1.0.0 | Synth (Instrument) | 2025-11-13 |
| Words | 💡 Ideated | - | Utility (MIDI Sequencer) | 2025-11-13 |
| PadForge | 💡 Ideated | - | Synth (Instrument) | 2025-11-14 |
| AngelGrain | 📦 Installed | 1.0.0 | Audio Effect (Granular Delay) | 2025-11-19 |

| HarmInt | 🚧 Stage 2 | - | Audio Effect (Guitar Harmonizer) | 2026-04-03 |
| TimeReversedSounds | 💡 Ideated | - | Effect | 2026-04-03 |
**For detailed plugin information (lifecycle timeline, known issues, parameters, etc.), see:**
`plugins/[PluginName]/NOTES.md`

## Entry Template

When adding new plugins to this registry, use this format:

```markdown
| [PluginName] | [Emoji] [State] | [X.Y.Z or -] | [Type or -] | YYYY-MM-DD |
```

Create corresponding `plugins/[PluginName]/NOTES.md` with full details:

```markdown
# [PluginName] Notes

## Status
- **Current Status:** [emoji] [State Name]
- **Version:** [X.Y.Z or N/A]
- **Type:** [Type]

## Lifecycle Timeline

- **YYYY-MM-DD:** [Event description]
- **YYYY-MM-DD (Stage N):** [Stage completion description]
- **YYYY-MM-DD (vX.Y.Z):** [Version release description]

## Known Issues

[Issue description or "None"]

## Additional Notes

[Any other relevant information - description, parameters, DSP, GUI, validation, formats, installation locations, use cases, etc.]
```



