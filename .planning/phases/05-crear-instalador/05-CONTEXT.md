# Phase 05: crear instalador - Context

**Gathered:** 2026-04-03
**Status:** Ready for planning

<domain>
## Phase Boundary

Un script de bootstrap completo (`scripts/install.ps1`) que, en una sola corrida:
1. Valida y/o instala las dependencias del entorno (JUCE, cmake, git)
2. Configura el sistema multi-agente (junctions Codex, Copilot config, Gemini probe) via `setup-sharing.ps1`
3. Genera el skeleton de un nuevo plugin JUCE dentro del repo (`plugins/<NombrePlugin>/`)
4. Inyecta dentro de `plugins/<NombrePlugin>/` el contexto necesario para abrir esa carpeta como workspace autónomo (`.claude/`, `.gemini/`, `PLUGINS.md`)
5. Ejecuta la configuración de CMake al final para validar, apoyándose en el auto-discovery del `CMakeLists.txt` raíz

El script **no** distribuye binarios compilados. Es un scaffolder de proyectos de plugin.

</domain>

<decisions>
## Implementation Decisions

### Plataformas e invocación
- Un único script PowerShell (`scripts/install.ps1`) que detecta el OS en runtime y bifurca la lógica necesaria
- Cubre Windows y macOS desde el primer release
- El usuario lo ejecuta al clonar el repo; no hay descarga separada

### Wizard interactivo
- El script conduce al usuario con preguntas: nombre del plugin, empresa, tipo (instrumento/efecto)
- No requiere flags ni archivo de config previo

### Skeleton del plugin
- Genera: `PluginProcessor.cpp`, `PluginProcessor.h`, `PluginEditor.cpp`, `PluginEditor.h`, `CMakeLists.txt`
- El `CMakeLists.txt` generado ya tiene el patrón cross-platform (WIN32 guard para AU) aplicado
- El plugin se crea dentro del repo en `plugins/<NombrePlugin>/`
- El `CMakeLists.txt` raíz no se edita; el alta queda resuelta por auto-discovery de `plugins/*/CMakeLists.txt`
- El directorio `plugins/<NombrePlugin>/` recibe `.claude/`, `.gemini/` y `PLUGINS.md` inyectados para poder abrirlo como workspace aislado en VS Code, Claude Code u otros agentes

### Setup de JUCE
- Detecta si JUCE ya está instalado en la ruta default (`C:/SDKs/JUCE` en Windows, `/Applications/JUCE` en macOS)
- Si ya existe: lo usa sin tocar
- Si no existe: lo descarga/instala en la ruta default

### Setup multi-agente
- Ejecuta `setup-sharing.ps1` automáticamente como parte de la corrida
- Incluye: junctions NTFS para Codex, actualización de `skill_directories` en Copilot config, Gemini probe
- Además del setup global, el scaffold del plugin expone el contexto local de agentes vía enlaces dentro de `plugins/<NombrePlugin>/`

### Post-instalación
- Ejecuta `cmake --preset` (o equivalente) al terminar para validar que el nuevo plugin configura correctamente
- No inicializa ni toca git

### Permisos
- Pide elevación admin/sudo solo cuando es necesario (ej. instalar JUCE en ruta de sistema)
- Notifica al usuario antes de pedir elevación

### Manejo de errores
- Si una dependencia falla: pregunta al usuario si quiere continuar o abortar (no falla silenciosamente ni continúa solo)

### Idempotencia
- Si el script se corre de nuevo, detecta qué ya está hecho y saltea esos pasos sin romper el estado existente

### Output
- Colores y checkmarks por paso, consistente con el estilo de `setup-windows.ps1` existente

### Documentación
- Sección "Quick Start" en `README.md` con el comando exacto a correr

### Claude's Discretion
- Estructura interna del script (funciones, helpers, orden de pasos)
- Mecanismo exacto de descarga de JUCE (git clone, zip download, etc.)
- Formato exacto de las preguntas del wizard
- Manejo de versiones de JUCE (siempre última, o fija)

</decisions>

<specifics>
## Specific Ideas

- El patrón de output con colores/checkmarks existe en `scripts/setup-windows.ps1` — reutilizar ese estilo
- El setup multi-agente ya está implementado en `setup-sharing.ps1` (fase 3.1) — el instalador lo llama, no lo reimplementa
- El patrón WIN32 guard para el CMakeLists del plugin nuevo ya existe en `GainKnob` y `DriveVerb` — usar como template

</specifics>

<deferred>
## Deferred Ideas

- Ninguna — la discusión se mantuvo dentro del scope de la fase.

</deferred>

---

*Phase: 05-crear-instalador*
*Context gathered: 2026-04-03*
