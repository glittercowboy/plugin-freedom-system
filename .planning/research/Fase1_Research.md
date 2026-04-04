# Fase 1: Cimientos (Infraestructura) - RESEARCH

## 1. Refactorización de CMakeLists.txt Raíz
- **Variable de JUCE:** Actualmente hardcodeada a `/Applications/JUCE`. Se debe parametrizar como `JUCE_PATH` con un valor por defecto que dependa del OS.
- **Configuración de Salida:** Se debe centralizar `JUCE_VST3_DESTINATION` y `JUCE_AU_DESTINATION` para evitar hardcodeos en plugins o scripts manuales.
- **Detección de OS:** Usar `if(APPLE)` y `if(WIN32)` para establecer variables globales de compilación.

## 2. Validación de Entorno (scripts/setup-windows.ps1)
- **Requisitos:**
  - `cmake.exe` en el PATH.
  - `git.exe` en el PATH.
  - Microsoft Visual C++ Compiler (vcvarsall.bat o MSBuild).
  - JUCE Framework descargado en `C:\SDKs\JUCE` (o ruta configurable).
- **Flujo de Script:**
  1. Verificar herramientas de CLI.
  2. Verificar existencia de JUCE.
  3. Ejecutar CMake para generar la caché de compilación inicial.

## 3. Patrón de Detección de OS en Plugins
- **Formatos:** AU solo debe habilitarse en `APPLE`.
- **Estructura Recomendada:**
  ```cmake
  set(FORMATS VST3 Standalone)
  if(APPLE)
      list(APPEND FORMATS AU)
  endif()
  juce_add_plugin(PluginName ... FORMATS ${FORMATS})
  ```
- **WebView:** Mantener `JUCE_WEB_BROWSER=1` y verificar que los recursos binarios se manejen correctamente en Windows (JUCE_ADD_BINARY_DATA es agnóstico).

## 4. Riesgos Identificados
- Diferencias de encoding en scripts de PowerShell vs Bash.
- Rutas con espacios en `C:\Program Files` que pueden romper CMake si no se protegen con comillas adecuadamente.
- Permisos de escritura para la instalación de VST3 en `C:\Program Files\Common Files\VST3`.
