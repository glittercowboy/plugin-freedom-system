# Mapeo de Dependencias macOS

## Rutas Hardcodeadas
- `/Applications/JUCE`: Presente en `CMakeLists.txt` raíz y plugins. Debe ser una variable parametrizada.
- `~/Library/Audio/Plug-Ins/`: Carpeta de instalación estándar en macOS. Debe alternar con `C:\Program Files\Common Files\VST3` en Windows.
- `/usr/local/bin`: Referenciada en algunos scripts para herramientas globales.

## Comandos Críticos (Diferencias)
- `codesign`: Requisito en macOS para plugins. No existe equivalente directo necesario para desarrollo local en Windows.
- `stat -f "%Sm"`: Usado para verificar fechas de modificación de archivos. En Windows se debe usar `Get-Item`.
- `rm -rf`: Usado para limpieza. En PowerShell se debe usar `Remove-Item -Recurse -Force`.
- `cp -R`: Usado para instalación. En PowerShell se debe usar `Copy-Item -Recurse`.

## WebView
- El esquema `juce://` para recursos locales funciona en macOS, pero JUCE recomienda `https://` para compatibilidad cruzada en algunos contextos de Windows. Se debe verificar la implementación en los plugins actuales.
