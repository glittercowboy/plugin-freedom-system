# Phase 4: estabilizacion - Context

**Gathered:** 2026-04-03
**Status:** Ready for planning

<domain>
## Phase Boundary

Validar el flujo end-to-end de Windows con el plugin `GainKnob`: build → install → pluginval. Corregir rutas hardcodeadas en archivos de troubleshooting y skills, convirtiéndolas a tokens parametrizables para que la Fase 5 (instalador) las inyecte. Asegurar que los cambios no rompan el flujo macOS sin requerir validación en macOS. Crear instalador es Fase 5.

</domain>

<decisions>
## Implementation Decisions

### Alcance de validación Windows
- Criterio de éxito: build + install + pluginval pasan con `GainKnob`
- Ruta de instalación VST3: per-user (`%LOCALAPPDATA%\Programs\Common\VST3`) primero — sin elevación, ideal para desarrollo
- WebView2 explícito requerido: habilitar `NEEDS_WEBVIEW2` en CMakeLists de GainKnob y configurar user-data folder para evitar fallback al backend IE
- Build reproducible: agregar `CMakePresets.json` al repo para configure/build/test en Windows y macOS

### Abstracción de rutas
- Todos los archivos con rutas hardcodeadas (rutas únicas de usuario o de sistema) se convierten a tokens en esta fase
- Formato de tokens: `{{JUCE_DIR}}`, `{{VST3_USER_PATH}}`, `{{VST3_SYSTEM_PATH}}`, `{{PLUGINVAL_PATH}}`
- La inyección de valores reales es responsabilidad de la Fase 5 (instalador) — esta fase solo convierte a tokens

### Guardrails macOS
- No hay acceso a macOS para validación activa
- El planner debe incluir una restricción explícita en cada tarea: ningún cambio que altere el flujo macOS sin justificación documentada
- Los archivos de build/scripts macOS no se modifican a menos que sea estrictamente necesario para el fix Windows

### Manejo de fallos
- Si algo falla durante la validación: fix-in-place antes de avanzar a la siguiente tarea
- Si el fix no es obvio: el agente para y pide input al usuario — no avanza sin resolución

### Claude's Discretion
- Estructura exacta de `CMakePresets.json` (targets, configs, nombres de presets)
- Herramienta de auditoría para detectar archivos con rutas hardcodeadas
- Orden de tareas dentro de la fase

</decisions>

<specifics>
## Specific Ideas

- La conversión de rutas a tokens es preparación para el instalador de Fase 5, no un refactor independiente
- WebView2 user-data folder: evitar rutas absolutas, preferir rutas relativas al directorio de trabajo del plugin o a `%APPDATA%`
- `CMakeUserPresets.json` local (overrides por máquina) debe estar en `.gitignore`

</specifics>

<deferred>
## Deferred Ideas

- Inyección real de tokens durante instalación — Fase 5
- Validación activa en macOS — requiere acceso al sistema; diferir o delegar externamente
- Instalador multiplataforma — Fase 5

</deferred>

---

*Phase: 04-estabilizacion*
*Context gathered: 2026-04-03*
