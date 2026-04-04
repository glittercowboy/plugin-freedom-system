# Phase 7: Portabilidad Real del Workspace Autónomo - Research

**Researched:** 2026-04-03  
**Domain:** PowerShell bootstrap, workspace injection, CMake topology, platform-specific agent guidance  
**Confidence:** MEDIUM

<user_constraints>
## User Constraints (from CONTEXT.md)

### 1. Normalización de Rutas e Inyección
- La estrategia: el instalador inyectará rutas absolutas reales calculadas dinámicamente según la máquina y el usuario que ejecute el proceso.
- El formato de barras: se utilizarán barras invertidas (`\`) o barras normales (`/`) según el contexto de uso (ej: `\` para comandos shell, `/` para configuraciones de CMake).
- Soporte multi-plataforma: el sistema inyectará contenido específico según detecte un entorno Windows o macOS en tiempo de ejecución.
- Legacy macOS Paths: se aplicará una limpieza total de cualquier referencia a rutas absolutas de macOS (ej: `/Users/...`) al generar el entorno Windows.

### 2. Sincronización de PLUGINS.md
- Referencia de Plugins: cada nuevo plugin se registrará en `PLUGINS.md` utilizando rutas relativas simples (ej: `./plugins/GainKnob`).
- Metadatos por entrada: se incluirá automáticamente la fecha de creación, la plataforma de origen (Win/Mac) y una descripción breve extraída del brief.
- Auto-Sincronización: el sistema monitorizará cambios de nombre en las carpetas de plugins y actualizará `PLUGINS.md` automáticamente para evitar enlaces rotos.

### 3. Criterios de Workspace Autónomo
- Inyección de dependencias: se copiará localmente todo lo necesario para el desarrollo del plugin, incluyendo presets de CMake y el ecosistema completo de agentes de IA en `.claude/`.
- Sincronización global: los plugins mantendrán una conexión con el repositorio raíz para recibir actualizaciones de lógica, scripts y mejoras globales del sistema.
- Validación de autonomía: el éxito de la fase se verificará mediante un "Build Aislado", compilando el plugin en una carpeta temporal fuera del árbol del proyecto principal.

### 4. Modismos de Plataforma (Windows Focus)
- Instalación de software: las guías mencionarán `winget`, `choco` y las URLs oficiales de descarga como métodos válidos.
- Rutas de sistema: se utilizarán variables de entorno estándar de Windows (ej: `%AppData%`, `%USERPROFILE%`).
- Filtrado dinámico: las instrucciones y guías ocultarán dinámicamente las referencias a scripts de shell (`.sh`) cuando el sistema detecte que se está ejecutando en Windows, mostrando únicamente equivalentes en PowerShell (`.ps1`).

### Claude's Discretion
- No se indicaron áreas de discreción separadas en `07-CONTEXT.md`; la planificación debe tratar el contexto anterior como constraining input.

### Deferred Ideas (OUT OF SCOPE)
- No se indicaron ideas diferidas separadas en `07-CONTEXT.md`.
</user_constraints>

<phase_requirements>
## Phase Requirements

| ID | Description | Research Support |
|----|-------------|------------------|
| Tarea 4.2 | Close the workspace portability gap left open by Phase 4 stabilization | Current installer injection still contains shared guidance that can leak macOS samples into Windows-scaffolded workspaces; the planner must decide where to specialize guidance versus where to keep shared assets. |
| PH5-SCAFFOLD | Make the Phase 5 scaffold genuinely autonomous | `scripts/install.ps1` already creates the plugin folder and injects workspace context, but the generated scaffold is still root-centric and not yet proven to build outside the main repo tree. |
</phase_requirements>

## Summary

Phase 7 is not just a documentation cleanup. The current bootstrap flow injects `.claude/`, `.gemini/`, and `PLUGINS.md` into the plugin workspace, but the injected guidance still carries macOS-flavored samples and repo-root assumptions. The most visible stale example is the `darwin`/`/Users/username/JUCE` config sample in `.claude/commands/setup.md`, which is verbatim-copied into `.claude/skills/system-setup/SKILL.md` by `scripts/Convert-CommandsToSkills.ps1`.

The deeper constraint is the build topology. The repository root `CMakeLists.txt` owns `project()`, `add_subdirectory(${JUCE_PATH})`, and auto-discovery of `plugins/*/CMakeLists.txt`, so a plugin folder by itself is not currently a standalone CMake project. If Phase 7 must prove "Build Aislado" from a temp directory outside the repo tree, the planner needs a standalone build entrypoint or a copied minimal build skeleton, not only a linked workspace.

The second plan, around `PLUGINS.md`, is also a semantics decision, not a pure sync fix. `scripts/install.ps1` currently injects `PLUGINS.md` as a file link, while `setup-sharing.ps1` uses junctions for directories and copies `.md` agent files. There is no rename watcher or refresh loop today, so the planner should treat auto-sync as missing functionality and decide whether to implement an explicit refresh helper, a watcher, or a different manifest model.

**Primary recommendation:** plan this phase as two coordinated changes: source cleanup for injected guidance, and an explicit autonomy model for workspace state plus isolated build validation.

## Standard Stack

### Core
| Component | Current role | Why it matters |
|-----------|--------------|----------------|
| PowerShell 7 | installer and sharing orchestration | All bootstrap and verification entrypoints are already `pwsh`-based. |
| CMake 3.22+ | root build system and presets | The repo root controls the build graph and preset selection. |
| JUCE 8.0.12 | plugin framework | Installer pins this version and the repo assumes a JUCE checkout. |
| `.claude` command/skill tree | injected agent guidance | The workspace inherits this tree verbatim through the installer/share step. |

### Supporting
| Component | Current role | When to use |
|-----------|--------------|-------------|
| NTFS junctions | directory sharing for Codex skills | Windows sharing path for `.claude/skills`. |
| Hardlinks / symlinks | file sharing for `PLUGINS.md` | Current file-link mechanism in `scripts/install.ps1`. |
| `verify-multi-agent-sharing.ps1` | sharing verification | Baseline check for Codex/Copilot/Gemini sync state. |

### Alternatives Considered
| Instead of | Could use | Tradeoff |
|------------|-----------|----------|
| Hardlinked `PLUGINS.md` | Copied manifest plus explicit refresh | More portable and rename-aware, but needs an update path. |
| Repo-root-only CMake | Standalone wrapper project in the plugin folder | More autonomous, but duplicates some build setup. |
| Verbatim copied guidance | Platform-specific generation per host | Better UX, but requires cleanup in the command/skill source chain. |

## Architecture Constraints

### Recommended Project Structure
```text
scripts/
  install.ps1
  setup-sharing.ps1
  verify-multi-agent-sharing.ps1
  Convert-CommandsToSkills.ps1
.claude/
  commands/
  skills/
  hooks/
plugins/<PluginName>/
  CMakeLists.txt
  Source/
  .claude/   # injected workspace context
  .gemini/   # injected workspace context
  PLUGINS.md # workspace registry anchor or sync target
```

### Pattern 1: Installer-Driven Workspace Injection
**What:** `scripts/install.ps1` resolves host/platform metadata, scaffolds the plugin, and injects shared workspace context.  
**When to use:** Always for Phase 5/7 bootstrap flows.  
**Current implementation:** `Get-WorkspaceInjectionSpecs()` returns `.claude`, `.gemini`, and `PLUGINS.md`; `New-InjectedWorkspaceContext()` applies directory links or file links.  
**Implication:** The planner should keep this as the central seam instead of sprinkling file-copy logic across multiple scripts.

### Pattern 2: Verbatim Command-to-Skill Conversion
**What:** `scripts/Convert-CommandsToSkills.ps1` copies `.claude/commands/*.md` into `.claude/skills/<name>/SKILL.md` without rewriting content.  
**When to use:** Whenever a command becomes shared skill guidance.  
**Implication:** Fix stale examples at the command source, or they will reappear in generated skill material.

### Pattern 3: Root-Owned Build Graph
**What:** The root `CMakeLists.txt` owns JUCE discovery and plugin auto-discovery.  
**When to use:** Existing repo-root builds.  
**Implication:** A standalone temp-folder build needs an explicit wrapper or copied root build scaffold.

### Anti-Patterns to Avoid
- Hardcoding `/Users/...` or `darwin` in workspace guidance that can be injected into Windows workspaces.
- Treating a file link as an auto-sync mechanism for `PLUGINS.md` rename events.
- Assuming `plugins/<PluginName>/CMakeLists.txt` can configure by itself outside the repo root.
- Hiding platform-specific guidance only in README while leaving stale examples in the command/skill source chain.

## Don't Hand-Roll

| Problem | Don't Build | Use Instead | Why |
|---------|-------------|-------------|-----|
| Guidance portability | Ad hoc string replacements scattered across docs | A single source-of-truth cleanup in the command/skill chain | `Convert-CommandsToSkills.ps1` copies content verbatim, so the source must be correct. |
| Plugin registry sync | Manual edits after rename/move | An explicit refresh/sync step plus verification | The current file-link model is not rename-aware. |
| Standalone plugin build | Rely on repo-root discovery only | Standalone build wrapper or copied minimal root scaffold | The current root CMake project is not self-contained at the plugin folder level. |
| Platform specialization | One generic doc for all hosts | Host-aware branches or generated host-specific guidance | Windows-focused workspaces should not surface macOS-only sample values as the default. |

**Key insight:** the phase is really about replacing implicit coupling with explicit ownership: source guidance, workspace state, and build entrypoint each need a clear owner and a verification path.

## Common Pitfalls

### Pitfall 1: Link semantics mistaken for sync
**What goes wrong:** `PLUGINS.md` is linked once and assumed to stay correct after folder moves or renames.  
**Why it happens:** hardlinks/symlinks are not the same thing as an update watcher or registry refresh.  
**How to avoid:** define one sync model and test rename/move behavior explicitly.  
**Warning signs:** broken plugin entry after a folder rename, stale workspace registry, or a link that exists but points to the wrong content.

### Pitfall 2: Standalone build assumed from plugin folder alone
**What goes wrong:** the planner assumes `plugins/<PluginName>/CMakeLists.txt` can configure a temp workspace by itself.  
**Why it happens:** the current root `CMakeLists.txt` supplies the project context and plugin discovery.  
**How to avoid:** include a standalone configure entrypoint in the plan and validate it in a temp directory outside the repo tree.  
**Warning signs:** configure fails when the plugin folder is copied out of the repo, or JUCE is not discovered.

### Pitfall 3: Stale macOS examples survive conversion
**What goes wrong:** `/Users/username/JUCE` and `darwin` remain visible in Windows-scaffolded guidance.  
**Why it happens:** the command-to-skill converter is verbatim, and the current source docs still carry macOS samples.  
**How to avoid:** fix `.claude/commands/setup.md` and the generated system-setup skill chain at the source.  
**Warning signs:** Windows users see macOS sample JSON in setup guidance or generated skill docs.

### Pitfall 4: Verification only proves the shared repo case
**What goes wrong:** tests stop at root-repo bootstrap and never exercise the autonomous workspace path.  
**Why it happens:** existing validation focuses on install/share preflight, not isolated plugin-tree builds.  
**How to avoid:** add a temp-folder isolated build smoke test and a registry sync test.  
**Warning signs:** install passes, but a copied plugin folder cannot configure or the registry breaks after renaming.

## Validation Strategy

- Use `scripts/install.ps1` in dry-run and real-run modes on the target host to inspect the injected workspace contents.
- Run `scripts/verify-multi-agent-sharing.ps1` after installation to keep the existing Codex/Copilot/Gemini checks green.
- Add a temp-directory isolated build smoke test that copies or stages the plugin workspace outside the repo tree and attempts configure/build there.
- Add a rename/move smoke test for the plugin folder and confirm `PLUGINS.md` stays consistent after the move.
- Inspect the generated workspace guidance on Windows and macOS to confirm there are no stale `darwin` or `/Users/...` examples in Windows-facing output.

## Open Questions

1. **What is the canonical `PLUGINS.md` model for a standalone plugin workspace?**
   - What we know: current code uses a file link for `PLUGINS.md`.
   - What is unclear: whether the phase wants a live link, a copied local manifest, or a generated sync target.
   - Recommendation: make the sync model explicit in the plan before editing scripts.

2. **How will the isolated build be bootstrapped outside the repo tree?**
   - What we know: the root CMake project owns `project()` and plugin discovery.
   - What is unclear: whether to copy root CMake files, create a wrapper project, or stage a temp workspace with minimal scaffolding.
   - Recommendation: plan this as a dedicated build-entrypoint task, not a doc-only task.

3. **Which files should own platform-specialized guidance?**
   - What we know: `.claude/commands/setup.md` is verbatim-copied into `.claude/skills/system-setup/SKILL.md`.
   - What is unclear: whether host-specific filtering should happen at source, during conversion, or at runtime.
   - Recommendation: fix the source docs first, then add runtime filtering only if the plan still needs host-specific divergence.

4. **Do we need a new `SETUP_WINDOWS.md` file, or should the Windows guidance stay in `README.md` and the setup skill chain?**
   - What we know: `SETUP_WINDOWS.md` is referenced by requirements, but it does not exist in the repo.
   - What is unclear: whether that is an implementation gap or a documentation naming placeholder.
   - Recommendation: decide this explicitly during planning so the docs work is not under-scoped.

## Sources

### Primary (HIGH confidence)
- [scripts/install.ps1](D:/ProyectosDesarrollo/plugin-freedom-system/scripts/install.ps1) - workspace injection specs, file-link behavior for `PLUGINS.md`, scaffold generation, and platform-aware bootstrap flow.
- [scripts/setup-sharing.ps1](D:/ProyectosDesarrollo/plugin-freedom-system/scripts/setup-sharing.ps1) - current Windows junction model, macOS early-exit behavior, and agent copy semantics.
- [scripts/Convert-CommandsToSkills.ps1](D:/ProyectosDesarrollo/plugin-freedom-system/scripts/Convert-CommandsToSkills.ps1) - verbatim command-to-skill propagation.
- [CMakeLists.txt](D:/ProyectosDesarrollo/plugin-freedom-system/CMakeLists.txt) - root build graph, JUCE discovery, and plugin auto-discovery.
- [CMakePresets.json](D:/ProyectosDesarrollo/plugin-freedom-system/CMakePresets.json) - current host-specific preset model.
- [.claude/commands/setup.md](D:/ProyectosDesarrollo/plugin-freedom-system/.claude/commands/setup.md) - stale macOS sample config that propagates into skills.
- [.claude/skills/system-setup/SKILL.md](D:/ProyectosDesarrollo/plugin-freedom-system/.claude/skills/system-setup/SKILL.md) - same stale sample and Windows wrapper guidance.
- [.claude/skills/system-setup/references/validation-workflow.md](D:/ProyectosDesarrollo/plugin-freedom-system/.claude/skills/system-setup/references/validation-workflow.md) - platform-specific dependency guidance.
- [.claude/skills/system-setup/references/execution-notes.md](D:/ProyectosDesarrollo/plugin-freedom-system/.claude/skills/system-setup/references/execution-notes.md) - path handling and macOS-specific assumptions.
- [.planning/REQUIREMENTS.md](D:/ProyectosDesarrollo/plugin-freedom-system/.planning/REQUIREMENTS.md) - PH5-SCAFFOLD, Tarea 4.2, and the shared-state requirements.
- [.planning/STATE.md](D:/ProyectosDesarrollo/plugin-freedom-system/.planning/STATE.md) - phase ordering and the fact that Phase 7 depends on Phase 6.

### Secondary (MEDIUM confidence)
- [README.md](D:/ProyectosDesarrollo/plugin-freedom-system/README.md) - bootstrap docs and current first-time setup framing.
- [scripts/verify-multi-agent-sharing.ps1](D:/ProyectosDesarrollo/plugin-freedom-system/scripts/verify-multi-agent-sharing.ps1) - current verification baseline for shared workspace assets.

## Metadata

**Confidence breakdown:**
- Standard stack: HIGH - directly visible in the repo scripts and build files.
- Architecture: MEDIUM - the need for a standalone build entrypoint is an inference from the current root-owned CMake topology.
- Pitfalls: HIGH - the stale path samples and link semantics are directly observable in the source files.

**Research date:** 2026-04-03  
**Valid until:** 2026-04-10
