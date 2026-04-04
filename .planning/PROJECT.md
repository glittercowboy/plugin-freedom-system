# Proyecto: Soporte Nativo Windows para Plugin Freedom System (PFS)

## Objetivo
Transformar PFS en un sistema agnóstico al sistema operativo, permitiendo que todos los comandos (`/dream`, `/plan`, `/implement`, etc.) y la generación de plugins funcionen de forma nativa en **Windows (VST3)** manteniendo la compatibilidad total con **macOS (VST3/AU)**.

## Contexto
- **Repositorio original:** Diseñado exclusivamente para macOS con JUCE 8.
- **Usuario:** Facu (Windows 11, VS2022).
- **Meta Final:** Pull Request aceptado por el dueño del repo.

## Desafíos Clave
1.  **Infraestructura CMake:** Eliminar rutas hardcodeadas (`/Applications/JUCE`) y detectar el OS para configurar destinos de instalación (`C:\Program Files\Common Files\VST3` vs `~/Library/...`).
2.  **Scripting Dual:** Crear equivalentes en PowerShell (`.ps1`) para todos los scripts `.sh` actuales.
3.  **Agentes de Claude Code:** Actualizar los prompts y la lógica de los agentes para que detecten el OS y usen los comandos/rutas correctos.
4.  **Validación:** Integrar `pluginval` en Windows y manejar las diferencias de firmas/caché.

## Estado Inicial
- **OS Detectado:** Windows 11 (win32).
- **Compilador:** MSVC (Visual Studio 2022).
- **Build System:** CMake + Ninja/MSBuild.
