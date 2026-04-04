# Contexto de la Fase 7: Portabilidad Real del Workspace Autónomo

## 1. Normalización de Rutas e Inyección
- **Estrategia:** El instalador inyectará rutas absolutas reales calculadas dinámicamente según la máquina y el usuario que ejecute el proceso.
- **Formato de Barras:** Se utilizarán barras invertidas (`\`) o barras normales (`/`) según el contexto de uso (ej: `\` para comandos shell, `/` para configuraciones de CMake).
- **Soporte Multi-plataforma:** El sistema inyectará contenido específico según detecte un entorno Windows o macOS en tiempo de ejecución.
- **Legacy macOS Paths:** Se aplicará una limpieza total de cualquier referencia a rutas absolutas de macOS (ej: `/Users/...`) al generar el entorno Windows.

## 2. Sincronización de PLUGINS.md
- **Referencia de Plugins:** Cada nuevo plugin se registrará en `PLUGINS.md` utilizando rutas relativas simples (ej: `./plugins/GainKnob`).
- **Metadatos por Entrada:** Se incluirá automáticamente la fecha de creación, la plataforma de origen (Win/Mac) y una descripción breve extraída del brief.
- **Auto-Sincronización:** El sistema monitorizará cambios de nombre en las carpetas de plugins y actualizará `PLUGINS.md` automáticamente para evitar enlaces rotos.

## 3. Criterios de Workspace Autónomo
- **Inyección de Dependencias:** Se copiará localmente todo lo necesario para el desarrollo del plugin, incluyendo presets de CMake y el ecosistema completo de agentes de IA en `.claude/`.
- **Sincronización Global:** Los plugins mantendrán una conexión con el repositorio raíz para recibir actualizaciones de lógica, scripts y mejoras globales del sistema.
- **Validación de Autonomía:** El éxito de la fase se verificará mediante un "Build Aislado", compilando el plugin en una carpeta temporal fuera del árbol del proyecto principal.

## 4. Modismos de Plataforma (Windows Focus)
- **Instalación de Software:** Las guías mencionarán `winget`, `choco` y las URLs oficiales de descarga como métodos válidos.
- **Rutas de Sistema:** Se utilizarán variables de entorno estándar de Windows (ej: `%AppData%`, `%USERPROFILE%`).
- **Filtrado Dinámico:** Las instrucciones y guías ocultarán dinámicamente las referencias a scripts de shell (`.sh`) cuando el sistema detecte que se está ejecutando en Windows, mostrando únicamente equivalentes en PowerShell (`.ps1`).
