# Phase 6: Reconciliar Estado y Verificación - Context

**Gathered:** 2026-04-03
**Status:** Ready for planning

<domain>
## Phase Boundary

Restaurar el estado de planificación de forma confiable: reconciliar los marcadores de ROADMAP/STATE con los artefactos reales de las fases, y crear los VERIFICATION.md faltantes para las fases 03.1 y 04 — de modo que el cierre del milestone pueda evaluarse mecánicamente de nuevo.

No incluye trabajo de implementación nueva ni evidencia runtime (eso es Phase 8).

</domain>

<decisions>
## Implementation Decisions

### Regla de reconciliación de marcadores

- **Regla para planes:** Si existe un SUMMARY del plan y el script de verificación automatizado sale con código 0, el marcador del plan se marca `[x]` en ROADMAP. Los checks manuales de runtime se registran en VERIFICATION.md pero no bloquean el marcador.
- **Regla para fases:** La misma regla aplica. Si todos los planes de una fase tienen SUMMARY + checks verdes, la fase se marca como completada tanto en ROADMAP como en STATE.md.
- **Actualización simultánea:** ROADMAP y STATE.md se reconcilian en la misma operación (06-01). No son pasos separados.
- **Caso concreto:** 03.1-02 se marca `[x]` en ROADMAP — tiene SUMMARY + `verify-multi-agent-sharing.ps1` exits 0.

### Estructura del VERIFICATION.md

- **Formato:** Liviano — una página con: frontmatter (phase, status, veredicto), goal de la fase, lista de requirements con estado individual, y bloqueadores explícitos.
- **Sin task-by-task:** No se documenta tarea por tarea; el granulado es a nivel de requirement.
- **Veredicto global obligatorio:** Frontmatter incluye `status:` con uno de: `complete`, `partial`, `pending_human`.
- **Definición de valores:**
  - `complete` — todo implementado y verificado con evidencia suficiente (SUMMARY + script verde)
  - `partial` — implementación completa pero runtime evidence pendiente (human-gated)
  - `pending_human` — requiere acción humana explícita antes de poder evaluar

### Items bloqueados por runtime (Phase 04)

- **Veredicto de Phase 04:** `partial` — implementación completa, dos items sin evidencia runtime.
- **Representación de cada blocker:** Campo `blocker:` por item que incluye qué falta y en qué fase se cierra.
  - Ejemplo: `blocker: DAW load not tested; closes in Phase 8 (08-01-PLAN.md)`
  - Tarea 4.1 → blocker: DAW checkpoint pendiente; cierra en Phase 8
  - Tarea 4.3 → blocker: no se dispuso de macOS machine; cierra en Phase 8

### Items manuales de Phase 03.1 (Copilot, Codex, Gemini)

- **Decisión:** Los tres manual items (Copilot restart skill discovery, Codex CLI skill resolution, Gemini instructions load) quedan **waived** para el milestone v1.0.
- **Veredicto de Phase 03.1:** `partial` — verify script exits 0, todos los SUMMARYs completos, pero runtime UI no verificado.
- **Dónde se documentan:** En el backlog del milestone (ROADMAP o sección dedicada), no en el VERIFICATION.md de 03.1.
- **VERIFICATION.md de 03.1** no menciona los manual items waived — los lista el backlog.

### Claude's Discretion

- Orden exacto de secciones dentro del VERIFICATION.md
- Wording de los mensajes de estado individuales
- Cómo formatear la lista de requirements (tabla vs lista plana)

</decisions>

<code_context>
## Existing Code Insights

### Reusable Assets

- `scripts/verify-multi-agent-sharing.ps1` — exits 0 con 36 junctions vivos; evidencia directa para VERIFICATION.md de 03.1
- `.planning/phases/03.1-multi-agent-symlinks/03.1-VALIDATION.md` — tiene tabla de tareas con requirements mapeados; fuente de referencia para el VERIFICATION.md
- `.planning/phases/04-estabilizacion/04-VALIDATION.md` — tabla por tarea con Tarea 4.1/4.2/4.3 mapeados; fuente para VERIFICATION.md de 04
- `v1.0-MILESTONE-AUDIT.md` — lista exacta de orphaned requirements con evidencia citada; fuente directa para blocker fields

### Established Patterns

- Frontmatter YAML con `phase:`, `status:`, `slug:` — patrón establecido en VALIDATION.md y SUMMARYs
- SUMMARYs documentan `requirements-completed:` como lista — referencia para trazar qué está cerrado

### Integration Points

- ROADMAP.md: marcadores de planes y fases para 03.1 y 04
- STATE.md: sección `## Progress` y marcadores de fase
- `.planning/phases/03.1-multi-agent-symlinks/` y `.planning/phases/04-estabilizacion/` — donde viven los nuevos VERIFICATION.md

</code_context>

<specifics>
## Specific Ideas

- El VERIFICATION.md debe ser parseable mecánicamente en auditorías futuras — frontmatter con campos estructurados es prioritario sobre narrativa libre.
- Los blockers apuntan explícitamente al plan de cierre (ej. `08-01-PLAN.md`) para mantener trazabilidad sin tener que buscar en el roadmap.

</specifics>

<deferred>
## Deferred Ideas

- Verificación runtime de Copilot skill discovery (restart test) — backlog milestone v1.0
- Verificación runtime de Codex CLI skill resolution — backlog milestone v1.0
- Verificación runtime de Gemini instructions load — backlog milestone v1.0

</deferred>

---

*Phase: 06-reconciliar-estado-y-verificacion*
*Context gathered: 2026-04-03*
