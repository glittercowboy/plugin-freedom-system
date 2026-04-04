# Roadmap: Soporte Nativo Windows

## Fase 1: Cimientos (Infraestructura)
- [ ] **Tarea 1.1:** Refactorizar `CMakeLists.txt` raíz para usar `find_package(JUCE)` o variable configurable.
- [ ] **Tarea 1.2:** Crear `scripts/setup-windows.ps1` para validar entorno.
- [ ] **Tarea 1.3:** Implementar lógica de detección de OS en `CMakeLists.txt` de plugins.

## Fase 2: Automatización
- [x] **Tarea 2.1:** Portar `build-and-install.sh` a `build-and-install.ps1`.
- [x] **Tarea 2.2:** Portar utilidades de validación y caché a PowerShell.
- [x] **Tarea 2.3:** Crear wrappers de PowerShell para los comandos principales.

### Phase 2: automatizacion

**Goal:** Windows automation parity for build, validation cache, and primary command entrypoints without regressing the existing macOS shell workflow.
**Requirements**: Tarea 2.1, Tarea 2.2, Tarea 2.3, R2.1, R2.2, R2.3, R4.1
**Depends on:** Phase 1
**Plans:** 3 plans

Plans:
- [x] 02-01-PLAN.md — Shared PowerShell automation primitives and validation cache port
- [x] 02-02-PLAN.md — Seven-phase Windows build/install PowerShell script
- [x] 02-03-PLAN.md — Platform-aware wrappers and hook dispatch for Windows

**Status:** Complete (2026-04-02)

## Fase 3: Cerebro (Agentes & Skills)
- [x] **Tarea 3.1:** Actualizar instrucciones del `dsp-agent` para manejo de tipos C++ agnósticos.
- [x] **Tarea 3.2:** Modificar `gui-agent` para manejar esquemas `https://` en WebView Windows.
- [x] **Tarea 3.3:** Adaptar `validation-agent` para usar `pluginval.exe`.

### Phase 3: cerebro-agentes

**Goal:** Adapt dsp-agent, gui-agent, and validation-agent skill instructions for Windows compatibility — C++ type-agnostic handling in dsp-agent, https:// WebView scheme support in gui-agent, and pluginval.exe integration in validation-agent.
**Directory:** `.planning/phases/03-cerebro-agentes/`
**Requirements**: Tarea 3.1, Tarea 3.2, Tarea 3.3
**Depends on:** Phase 2
**Plans:** 2 plans

Plans:
- [x] 03-01-PLAN.md — dsp-agent + gui-agent Windows platform sections (type mapping + WebView URL scheme)
- [x] 03-02-PLAN.md — validation-agent Windows pluginval.exe detection and VST3-only format selection

**Status:** Complete (2026-04-02)

### Fase 3.1: Soporte Multi-Agente (Gemini, Codex, Copilot) via Symlinks

**Goal:** Make all project skills and agents from `.claude/` available to Codex, Copilot, and Gemini CLI without duplicating files — using NTFS Junctions (Codex), `skill_directories` config (Copilot), and a Gemini CLI placeholder — sourced from the canonical `.claude/` directory.
**Directory:** `.planning/phases/03.1-multi-agent-symlinks/`
**Depends on:** Fase 3
**Plans:** 2 plans

Plans:
- [x] 03.1-01-PLAN.md — Commands-to-skills converter + idempotent setup-sharing.ps1 (Codex junctions, Copilot config, Gemini probe)
- [x] 03.1-02-PLAN.md — Junction verification script + README Multi-Agent section + .gemini placeholder

**Status:** Partial (2026-04-03)

## Fase 4: Estabilización
- [ ] **Tarea 4.1:** Probar flujo completo con `GainKnob` en Windows.
- [ ] **Tarea 4.2:** Corregir problemas de rutas en el sistema de troubleshooting.
- [ ] **Tarea 4.3:** Verificación cruzada en macOS para asegurar no regresiones.

### Phase 4: estabilizacion

**Goal:** Validate the end-to-end Windows workflow with the `GainKnob` plugin, fix remaining troubleshooting path issues, and verify macOS still works without regressions after the Windows compatibility changes.
**Directory:** `.planning/phases/04-estabilizacion/`
**Requirements**: Tarea 4.1, Tarea 4.2, Tarea 4.3
**Depends on:** Phase 3.1
**Plans:** 0 plans

**Plans:** 4 plans

Plans:
- [x] 04-01-PLAN.md — GainKnob Windows build preparation: CMakePresets.json + WebView2 opt-in + per-user VST3 default
- [x] 04-02-PLAN.md — Windows end-to-end validation: cmake configure → build → install → pluginval checkpoint
- [x] 04-03-PLAN.md — Hardcoded path tokenization in troubleshooting/ and .claude/ files
- [x] 04-04-PLAN.md — macOS non-regression static audit + regression checklist

**Status:** Partial (2026-04-03)

## Fase 5: Entrega
- [x] **Tarea 5.1:** Actualizar `README.md` con sección Windows.
- [x] **Tarea 5.2:** Generar reporte final de cambios para el dueño del repo.

### Phase 5: crear instalador

**Goal:** Ship a cross-platform PowerShell bootstrapper (`scripts/install.ps1`) that validates or installs JUCE/CMake/Git/toolchain prerequisites, runs multi-agent sharing, scaffolds a new JUCE plugin under `plugins/<Name>/`, and finishes with a preset-based CMake configure pass.
**Requirements**: PH5-BOOTSTRAP, PH5-SHARING, PH5-SCAFFOLD, PH5-README, PH5-REPORT
**Depends on:** Phase 4
**Plans:** 2 plans

Plans:
- [x] 05-01-PLAN.md — Bootstrapper runtime, plugin scaffold, and preset validation
- [x] 05-02-PLAN.md — README Quick Start, macOS prerequisite note, and delivery report

**Status:** Complete (2026-04-03)

### Phase 6: reconciliar estado y verificacion

**Goal:** Restore trustworthy planning state across ROADMAP, STATE, summaries, and phase verification artifacts so milestone closure can be evaluated mechanically again.
**Requirements**: MAL-01, MAL-02, MAL-03, MAL-04, MAL-05
**Gap Closure:** Closes audit contradictions between ROADMAP/STATE and phase artifacts; closes missing verification debt for Phase 03.1 and Phase 04.
**Depends on:** Phase 5
**Plans:** 2 plans

Plans:
- [x] 06-01-PLAN.md — Reconcile roadmap/state markers with actual phase artifacts and human checkpoints
- [x] 06-02-PLAN.md — Add phase-level verification artifacts for 03.1 and 04 with explicit pending/runtime blockers

**Status:** Complete (2026-04-03)

### Phase 7: portabilidad real del workspace autonomo

**Goal:** Make the installer-generated plugin workspace genuinely autonomous and platform-specialized by fixing injected guidance portability and link-synchronization behavior.
**Requirements**: Tarea 4.2, PH5-SCAFFOLD
**Gap Closure:** Closes standalone workspace portability and scaffold integration gaps found between Phases 03.1, 04, and 05.
**Depends on:** Phase 6
**Plans:** 2 plans

Plans:
- [x] 07-01-PLAN.md — Remove stale darwin and /Users examples from injected workspace guidance
- [x] 07-02-PLAN.md — Fix PLUGINS.md synchronization/link semantics and verify autonomous workspace behavior

**Status:** Complete (2/2 plans complete, 2026-04-03)

### Phase 8: evidencia real de validacion cruzada

**Goal:** Capture the missing real-host evidence for Windows DAW validation, installer bootstrap completion, and macOS non-regression so the remaining milestone gates can close on runtime proof.
**Requirements**: Tarea 4.1, Tarea 4.3, PH5-BOOTSTRAP, PH5-SHARING
**Gap Closure:** Closes the remaining human/runtime blockers for GainKnob Windows validation, real-host installer bootstrap, and macOS regression validation.
**Depends on:** Phase 7
**Plans:** 3 plans

Plans:
- [x] 08-01-PLAN.md — Run and document the pending Windows GainKnob DAW checkpoint
- [x] 08-02-PLAN.md — Complete a real-host installer bootstrap through sharing, scaffold injection, and final configure
- [x] 08-03-PLAN.md — Waived: macOS non-regression not executed because no Mac hardware was available

**Status:** Closed with waiver (2026-04-03)
