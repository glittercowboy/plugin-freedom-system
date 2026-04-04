# Phase 03: cerebro-agentes - Context

**Gathered:** 2026-04-02
**Status:** Ready for planning

<domain>
## Phase Boundary

Adaptar las instrucciones de los agentes dsp-agent, gui-agent y validation-agent para que funcionen correctamente en Windows, sin romper el flujo macOS existente. Los cambios son en los archivos de instrucciones/skill de cada agente, no en el código de los plugins.

</domain>

<decisions>
## Implementation Decisions

### Estructura de plataforma (aplica a los 3 agentes)
- Cada agente tendrá tres secciones claramente separadas: **Comportamiento común** (aplica siempre), **Windows**, **macOS**
- El agente auto-detecta el OS del contexto del sistema; si no hay información clara de plataforma, pregunta al usuario
- La estructura de secciones es **uniforme** en los 3 agentes para consistencia

### dsp-agent — Tipos C++ agnósticos
- Alcance: solo tipos Windows nativos (`DWORD`, `BOOL`, `HANDLE`, etc.)
- Reemplazo: usar equivalentes estándar C++ modernos (`uint32_t`, `bool`, `void*`)
- El agente refactoriza tipos no portátiles tanto en **código que él genera** como en **código existente del usuario** que encuentre
- Cuando hace un reemplazo, **explica al usuario** qué cambió y por qué (ej. "Reemplacé `DWORD` por `uint32_t` para portabilidad")

### gui-agent — WebView y esquemas de URL
- Esquema: `https://` en Windows, `file://` en macOS
- Las instrucciones deben incluir un **snippet de código C++ con `#ifdef JUCE_WINDOWS`** listo para copiar/pegar
- El gui-agent verifica el esquema correcto **como parte de su checklist de validación** antes de completar el trabajo
- Alcance de cambios WebView: esquema de URL + rutas de recursos web (CSS, JS, assets) + comunicación JS↔C++ (`callFunction`/`emitEvent`) si varía entre plataformas

### validation-agent — pluginval.exe
- Adaptar tanto el path del binario **como flags y parsing del output** (pluginval.exe puede diferir del binario macOS)
- El agente intenta **localizar pluginval.exe automáticamente** en paths comunes de Windows
- Si no se encuentra: **informar qué falló, saltar la validación con advertencia** (no falla duro)
- Formatos por plataforma: **VST3 en Windows**, **AU en macOS** (cada agente valida solo los formatos relevantes a su plataforma)

### Claude's Discretion
- Determinar qué paths comunes verificar para auto-detectar pluginval.exe en Windows
- Decidir si `callFunction`/`emitEvent` requieren diferencias reales en las instrucciones (investigar durante research)

</decisions>

<specifics>
## Specific Ideas

- El snippet de `#ifdef JUCE_WINDOWS` para WebView debe ser funcional y directo — no pseudocódigo
- Los reemplazos de tipos en dsp-agent deben seguir el estándar `<cstdint>` de C++11+

</specifics>

<deferred>
## Deferred Ideas

None — discussion stayed within phase scope.

</deferred>

---

*Phase: 03-cerebro-agentes*
*Context gathered: 2026-04-02*
