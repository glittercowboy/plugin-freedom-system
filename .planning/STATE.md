---
gsd_state_version: 1.0
milestone: v1.0
milestone_name: milestone
status: unknown
last_updated: "2026-04-02T21:39:29.066Z"
progress:
  total_phases: 4
  completed_phases: 2
  total_plans: 7
  completed_plans: 6
---

# Estado del Proyecto: Soporte Windows

## Hitos
- [ ] Fase 1: Infraestructura Agnóstica (CMake & Variables)
- [ ] Fase 2: Porting de Scripts (Bash -> PowerShell)
- [ ] Fase 3: Adaptación de Agentes (Prompts & Lógica)
- [ ] Fase 4: Validación & Testing en Windows
- [ ] Fase 5: Preparación de Merge Request (Limpieza & Documentación)

## Estado Actual
- **Fase:** 03.1-multi-agent-symlinks
- **Plan actual:** 03.1-02
- **Planes completados en la fase:** 1 de 2
- **Último cambio:** Plan 03.1-01 completado — NTFS junctions creados para Codex (36 skills), config Copilot actualizada, .gemini/instructions.md generado. Scripts `Convert-CommandsToSkills.ps1` y `setup-sharing.ps1` listos.
- **Acción sugerida:** Ejecutar plan 03.1-02 (verification script).

## Progress
- Phase 01-cimientos(infraestructura): 1/1 plans complete
- Plan 01-01: complete
- Phase 02-automatizacion: 3/3 plans complete
- Plan 02-01: complete
- Plan 02-02: complete
- Plan 02-03: complete
- Phase 03-cerebro-agentes: 2/2 plans complete
- Plan 03-01: complete
- Plan 03-02: complete
- Phase 03.1-multi-agent-symlinks: 1/2 plans complete
- Plan 03.1-01: complete

## Performance Metrics
- Last run: 2026-04-02
- Duration: 36 min
- Tasks: 2
- Files: 23

## Session
- Stopped at: Phase 05 context gathered
- Resume file: .planning/phases/05-crear-instalador/05-CONTEXT.md

## Accumulated Context

### Roadmap Evolution
- Phase 5 added: crear instalador
- JUCE_PATH is now a CMake CACHE variable with OS-specific defaults (C:/SDKs/JUCE on Windows, /Applications/JUCE on macOS); overridable via -DJUCE_PATH.
- Root CMakeLists.txt produces a FATAL_ERROR when JUCE_PATH does not exist, failing early with a clear message.
- JUCE_VST3_DESTINATION and JUCE_AU_DESTINATION are defined at root CMakeLists for a single per-project override point.
- WIN32 guard in per-plugin CMakeLists excludes the AU format on Windows; pattern established in GainKnob and DriveVerb.
- setup-windows.ps1 validates cmake, git, and JUCE; generates VS 2022 CMake cache; -SkipCmakeGen for CI tool-only checks.
- The Windows automation layer is additive and does not modify the existing bash workflow.
- Shared PowerShell helpers now cover logging, native execution, VS/MSBuild discovery via vswhere, pluginval lookup, and Windows install-path checks.
- Validation cache behavior is now implemented in PowerShell with JSON compatibility and DateTimeOffset-safe expiry checks.
- Windows build/install now has a dedicated PowerShell entrypoint that mirrors the seven-phase bash contract.
- Dry-run smoke output must remain on the success stream so `2>&1` captures phase markers and resolved install paths.
- VST3 install/verification is Windows-specific; AU is intentionally skipped.
- Windows wrapper entrypoints now delegate to the shared PowerShell implementation instead of duplicating build logic.
- The Windows session-start hook should remain non-blocking and report environment state instead of turning startup validation into a build gate.
- Stop-hook enforcement must skip placeholder `PLUGINS.md` entries until a real numeric stage is present.
- Setup documentation now points Windows users at the wrapper-based command path.
- `dsp-agent` now auto-detects Windows vs macOS, maps Windows-native DSP types to portable C++11 equivalents, and documents the HRESULT/BOOL edge cases inline.
- `gui-agent` now enforces `juce::WebBrowserComponent::getResourceProviderRoot()` for `goToURL()` and validates relative WebView resource paths across Windows and macOS.
- `validation-agent` now documents PowerShell-based `pluginval.exe` discovery via `Get-ToolState`, soft-fails when the tool is absent, and validates VST3-only on Windows while preserving the bash macOS flow.
- Multi-agent sharing uses NTFS Junctions (not SymbolicLinks) — no admin elevation required, works cross-drive C: <-> D:.
- Agent .md files are COPIED (not junctioned) to ~/.codex/agents/ because Windows NTFS junctions are directory-only.
- Command .md files are converted verbatim to .claude/skills/<name>/SKILL.md — no content transformation; non-Claude tools silently ignore Claude-specific frontmatter keys.
- Copilot config.json skill_directories is append-only — existing entries preserved when adding project skill path.
