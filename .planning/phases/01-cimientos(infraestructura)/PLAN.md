# Plan de Fase 1: Cimientos (Infraestructura)

Este plan establece la base técnica para el soporte multiplataforma (macOS/Windows), eliminando rutas hardcodeadas y automatizando la configuración del entorno en Windows.

## Tareas

### 1. Refactorización de CMakeLists.txt Raíz
- [ ] **1.1.1:** Definir variable `JUCE_PATH` con detección automática de OS.
  - macOS: `/Applications/JUCE` (default)
  - Windows: `C:/SDKs/JUCE` (default)
- [ ] **1.1.2:** Configurar `JUCE_VST3_DESTINATION` y `JUCE_AU_DESTINATION` de forma dinámica.
- [ ] **1.1.3:** Reemplazar `add_subdirectory(/Applications/JUCE ...)` por `add_subdirectory(${JUCE_PATH} ...)`.

### 2. Validación de Entorno (PowerShell)
- [ ] **1.2.1:** Crear `scripts/setup-windows.ps1`.
- [ ] **1.2.2:** Implementar chequeos de pre-requisitos:
  - `cmake --version`
  - `git --version`
  - Existencia de carpeta JUCE en `JUCE_PATH`.
- [ ] **1.2.3:** Generar caché de CMake (`cmake -B build -G "Visual Studio 17 2022"`) para validar el entorno.

### 3. Patrón Multiplataforma en Plugins
- [ ] **1.3.1:** Actualizar `plugins/GainKnob/CMakeLists.txt` como implementación de referencia.
  - Mover formatos (AU, VST3, Standalone) a una lista dinámica.
  - Excluir AU en entornos `WIN32`.
- [ ] **1.3.2:** Replicar el patrón en un segundo plugin (`DriveVerb`) para validar consistencia.

## Estrategia de Verificación

### Pruebas de Regresión (macOS)
- Ejecutar `cmake -B build` y verificar que la ruta de JUCE sigue siendo `/Applications/JUCE`.
- Compilar un plugin y verificar que el formato AU sigue generándose.

### Pruebas de Entorno (Windows)
- Ejecutar `.\scripts\setup-windows.ps1` y verificar que detecta correctamente las herramientas.
- Verificar que `cmake -B build` genera una solución de Visual Studio válida sin errores de "JUCE path not found".

## Criterios de Aceptación
1. El proyecto se configura correctamente en macOS sin cambios manuales.
2. El proyecto se configura correctamente en Windows (siempre que JUCE esté en la ruta esperada).
3. No hay rutas absolutas hardcodeadas en los archivos `CMakeLists.txt`.
