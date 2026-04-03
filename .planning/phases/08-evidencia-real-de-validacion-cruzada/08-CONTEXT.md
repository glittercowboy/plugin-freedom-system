# Phase 8: evidencia real de validacion cruzada - Context

**Gathered:** 2026-04-03
**Status:** Ready for planning

<domain>
## Phase Boundary

Ejecutar y documentar evidencia real de validación en tres checkpoints:
1. Windows DAW — cargar GainKnob en un DAW real con soporte VST3/AU
2. PFS bootstrap en host real — recibir workspace vía sharing, correr scaffold injection, y completar configure final
3. macOS non-regression — verificar que los cambios de Windows no rompieron el build/validación en macOS

El output de la fase son archivos de resultados dentro del repo con evidencia adjunta. No se trata de instalar el plugin como producto final, sino de capturar runtime proof para cerrar milestone gates.

</domain>

<decisions>
## Implementation Decisions

### Evidence — Windows DAW checkpoint
- Evidencia requerida: screenshot del plugin cargado en el DAW + log de pluginval
- DAW target: cualquier DAW con soporte VST3/AU instalado en la máquina (no se exige Reaper ni ningún DAW específico)

### Evidence — PFS bootstrap en host real
- Flujo: sharing → scaffold injection → configure final en host nuevo
- Evidencia requerida: terminal output mostrando que configure terminó sin errores
- No se requiere screenshot ni build adicional — el output del configure es suficiente

### Evidence — macOS non-regression
- Objetivo: confirmar que los cambios de Windows no rompieron macOS (no es una validación completa)
- Evidencia requerida: build + pluginval en macOS sin errores

### Failure protocol
- Si un checkpoint falla: **parar la fase** y no avanzar hasta resolver
- No se documenta-y-continúa; el fallo bloquea el avance

### Completion criteria
- Phase 8 está completa cuando los 3 checkpoints están documentados con su evidencia en archivos de resultados dentro del repo
- No hay un archivo consolidado único — cada checkpoint tiene su propio resultado

### Claude's Discretion
- Formato exacto de los archivos de resultados (nombre, estructura interna)
- Cómo organizar los artefactos de evidencia (screenshots/logs) dentro del repo

</decisions>

<specifics>
## Specific Ideas

- "Nos estamos ocupando de Windows, sin romper lo que ya existía para Mac" — macOS es non-regression, no validación nueva
- El bootstrap (08-02) es del entorno PFS en un host real, no del plugin installer como producto

</specifics>

<deferred>
## Deferred Ideas

None — discussion stayed within phase scope

</deferred>

---

*Phase: 08-evidencia-real-de-validacion-cruzada*
*Context gathered: 2026-04-03*
