# Research Fase 01: Cimientos (Infraestructura)

Investigación sobre la transición de la infraestructura de construcción de macOS a un entorno multiplataforma (Windows/macOS) utilizando JUCE y CMake.

## Standard Stack
- **JUCE Framework (7.x/8.x):** Motor principal de los plugins.
- **CMake (3.22+):** Sistema de generación de proyectos.
- **Visual Studio 17 2022 (MSVC):** Compilador estándar en Windows.
- **Ninja (Opcional):** Generador de construcción rápido para Windows.
- **PowerShell (5.1+):** Lenguaje de scripting para automatización de entorno.
- **pluginval (Windows x64):** Herramienta de validación de plugins de audio.

## Architecture Patterns
- **Detección Dinámica de JUCE:** En lugar de `add_subdirectory` con ruta fija, usar una variable `JUCE_PATH` configurable por el usuario o detectada automáticamente.
- **Estructura Agnostica de SO:**
  - `if(WIN32)`: Definir rutas como `%CommonProgramFiles%\VST3`.
  - `if(APPLE)`: Mantener rutas en `/Library/Audio/Plug-Ins/VST3`.
- **Target Logic:** El `CMakeLists.txt` de cada plugin debe usar `juce_add_plugin` y configurar las propiedades de salida de forma que el binario se mueva al directorio de instalación global tras la compilación.

## Don't Hand-Roll
- **Rutas de VST3:** No inventar rutas de instalación. Usar las convenciones de Windows para `VST3_PATH`.
- **Detección de VS:** No buscar el ejecutable `cl.exe` manualmente; dejar que CMake lo haga o usar `vswhere.exe` en scripts de setup.

## Common Pitfalls
- **Permisos de Carpeta:** En Windows, la carpeta `C:\Program Files\Common Files\VST3` suele requerir permisos de Administrador. El script de build debe manejar esto o usar un directorio de usuario para desarrollo.
- **Linker Errors (LNK):** Errores comunes si las librerías estáticas de JUCE no se compilan con el mismo Runtime Library (MT vs MD) que el plugin.
- **Rutas con Espacios:** Windows usa muchas rutas con espacios (ej. `Program Files`). Siempre usar comillas en CMake y PowerShell.

## Code Examples

### CMake: Detección Dinámica de JUCE
```cmake
set(JUCE_PATH "/Applications/JUCE" CACHE PATH "Path to JUCE source")
if(NOT EXISTS "${JUCE_PATH}/CMakeLists.txt")
    message(FATAL_ERROR "JUCE not found at ${JUCE_PATH}. Please set JUCE_PATH.")
endif()
add_subdirectory(${JUCE_PATH} JUCE)
```

### PowerShell: Validación de Herramientas
```powershell
function Check-Tool {
    param($Name, $Command)
    try {
        $version = Invoke-Expression "$Command" 2>$null
        Write-Host "[OK] $Name detectado: $version" -ForegroundColor Green
    } catch {
        Write-Error "[FAIL] $Name no encontrado. Por favor, instálalo."
    }
}

Check-Tool "CMake" "cmake --version | Select-Object -First 1"
```

## Confidence Score: 5/5
La arquitectura de CMake para JUCE es estándar y bien documentada. La transición a Windows es directa siempre que se manejen correctamente las rutas y el compilador MSVC.
