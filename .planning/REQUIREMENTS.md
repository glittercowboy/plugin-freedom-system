# Requisitos de Soporte Windows

## R1: Infraestructura de Construcción (CMake)
- **R1.1:** El `CMakeLists.txt` raíz debe buscar JUCE en una variable `JUCE_PATH` o en rutas comunes según el OS.
- **R1.2:** Los plugins deben instalarse automáticamente en la carpeta de sistema correspondiente (`Common Files\VST3` en Win, `Library/Audio/...` en Mac).
- **R1.3:** Soporte para generador "Visual Studio 17 2022" y "Ninja".

## R2: Automatización (PowerShell)
- **R2.1:** Script `scripts/build-and-install.ps1` que replique la lógica de 7 fases del original.
- **R2.2:** Manejo de errores nativo de PS y salida formateada para Claude Code.
- **R2.3:** Detección de herramientas (VS2022, CMake, pluginval) en el PATH.

## R3: Integración con Claude Code (Agentes)
- **R3.1:** El agente `foundation-shell-agent` debe generar archivos `.ideas/plan.md` que contemplen MSVC.
- **R3.2:** El agente `troubleshoot-agent` debe conocer errores comunes de MSVC (LNK errors, etc.).
- **R3.3:** Los hooks de Git y sesión deben funcionar en Windows.

## R4: Compatibilidad y Merge
- **R4.1:** Cero cambios destructivos en la lógica de macOS.
- **R4.2:** Documentación actualizada en `README.md` y `SETUP_WINDOWS.md`.

## R5: Bootstrap de Instalador (Phase 5)
- **PH5-BOOTSTRAP:** `scripts/install.ps1` valida o provisiona Git, CMake, JUCE y el toolchain nativo antes de generar un nuevo scaffold de plugin.
- **PH5-SHARING:** El instalador ejecuta el setup multi-agente soportado por el repo, incluyendo la sincronización de Codex, Copilot y Gemini cuando la plataforma lo permite.
- **PH5-SCAFFOLD:** El instalador crea `plugins/<PluginName>/` con los archivos base de JUCE, un `CMakeLists.txt` compatible con el patrón cross-platform del repositorio, e inyecta el contexto de workspace necesario para abrir ese directorio como proyecto autónomo (`.claude/`, `.gemini/`, `PLUGINS.md`).
- **PH5-README:** `README.md` documenta el flujo de bootstrap con el comando exacto y el wizard real de `scripts/install.ps1`.
- **PH5-REPORT:** Cada corrida de Phase 5 produce un reporte de entrega que distingue el comportamiento del instalador de la validación efectivamente realizada.

## Audit Gap Closure Traceability (v1.0)

Coverage summary: 12/23 requirements satisfied, 11/23 pending gap-closure phases as of the audit dated 2026-04-03.

| Requirement | Source phase | Audit status | Gap-closure phase | Next status |
| --- | --- | --- | --- | --- |
| MAL-01 | 03.1-multi-agent-symlinks | orphaned | Phase 6 | Pending |
| MAL-02 | 03.1-multi-agent-symlinks | orphaned | Phase 6 | Pending |
| MAL-03 | 03.1-multi-agent-symlinks | orphaned | Phase 6 | Pending |
| MAL-04 | 03.1-multi-agent-symlinks | orphaned | Phase 6 | Pending |
| MAL-05 | 03.1-multi-agent-symlinks | orphaned | Phase 6 | Pending |
| Tarea 4.1 | 04-estabilizacion | unsatisfied | Phase 8 | Pending |
| Tarea 4.2 | 04-estabilizacion | unsatisfied | Phase 7 | Pending |
| Tarea 4.3 | 04-estabilizacion | waived | Phase 8 | Waived (no macOS hardware available) |
| PH5-BOOTSTRAP | 05-crear-instalador | partial | Phase 8 | Pending |
| PH5-SHARING | 05-crear-instalador | partial | Phase 8 | Pending |
| PH5-SCAFFOLD | 05-crear-instalador | unsatisfied | Phase 7 | Pending |

Notes:
- `Tarea 4.3` was administratively waived at Phase 8 closeout because no macOS hardware was available; it is not backed by runtime proof.
- `PH5-BOOTSTRAP`, `PH5-SHARING`, and `PH5-SCAFFOLD` remain implemented but are reset to `Pending` for milestone-closure purposes until real verification is captured.
