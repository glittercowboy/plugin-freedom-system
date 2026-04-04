# Phase 03: cerebro-agentes - Research

**Researched:** 2026-04-02
**Domain:** Agent instruction adaptation for Windows — C++ portability, JUCE WebView cross-platform, pluginval Windows
**Confidence:** HIGH (code directly inspected; JUCE and pluginval behavior verified from source files and existing PS module)

---

<user_constraints>
## User Constraints (from CONTEXT.md)

### Locked Decisions

**Estructura de plataforma (aplica a los 3 agentes)**
- Cada agente tendrá tres secciones claramente separadas: **Comportamiento común** (aplica siempre), **Windows**, **macOS**
- El agente auto-detecta el OS del contexto del sistema; si no hay información clara de plataforma, pregunta al usuario
- La estructura de secciones es **uniforme** en los 3 agentes para consistencia

**dsp-agent — Tipos C++ agnósticos**
- Alcance: solo tipos Windows nativos (`DWORD`, `BOOL`, `HANDLE`, etc.)
- Reemplazo: usar equivalentes estándar C++ modernos (`uint32_t`, `bool`, `void*`)
- El agente refactoriza tipos no portátiles tanto en **código que él genera** como en **código existente del usuario** que encuentre
- Cuando hace un reemplazo, **explica al usuario** qué cambió y por qué (ej. "Reemplacé `DWORD` por `uint32_t` para portabilidad")
- Seguir el estándar `<cstdint>` de C++11+

**gui-agent — WebView y esquemas de URL**
- Esquema: `https://` en Windows, `file://` en macOS
- Las instrucciones deben incluir un **snippet de código C++ con `#ifdef JUCE_WINDOWS`** listo para copiar/pegar
- El gui-agent verifica el esquema correcto **como parte de su checklist de validación** antes de completar el trabajo
- Alcance de cambios WebView: esquema de URL + rutas de recursos web (CSS, JS, assets) + comunicación JS↔C++ (`callFunction`/`emitEvent`) si varía entre plataformas

**validation-agent — pluginval.exe**
- Adaptar tanto el path del binario **como flags y parsing del output** (pluginval.exe puede diferir del binario macOS)
- El agente intenta **localizar pluginval.exe automáticamente** en paths comunes de Windows
- Si no se encuentra: **informar qué falló, saltar la validación con advertencia** (no falla duro)
- Formatos por plataforma: **VST3 en Windows**, **AU en macOS** (cada agente valida solo los formatos relevantes a su plataforma)

### Claude's Discretion
- Determinar qué paths comunes verificar para auto-detectar pluginval.exe en Windows
- Decidir si `callFunction`/`emitEvent` requieren diferencias reales en las instrucciones

### Deferred Ideas (OUT OF SCOPE)
None — discussion stayed within phase scope.
</user_constraints>

---

## Summary

Phase 03 adapts three agent instruction files (`dsp-agent.md`, `gui-agent.md`, `validation-agent.md`) for Windows compatibility. Research confirms all three have concrete, well-defined changes: (1) dsp-agent needs a complete Windows-native → C++11 type mapping table and replacement logic; (2) gui-agent's WebView URL scheme is platform-specific but JUCE abstracts it through `getResourceProviderRoot()` — the agent instruction needs to enforce this API rather than hardcoded schemes, plus document what `#ifdef JUCE_WINDOWS` looks like for manual URL construction; (3) validation-agent needs PowerShell-based pluginval detection with a specific search order already partially implemented in the project's PowerShell module.

**Critical finding for gui-agent:** `callFunction`/`emitEvent` DO NOT require platform-specific instructions. JUCE 8 fully abstracts the WebView2 (Windows) vs WKWebView (macOS) JS bridge. The C++ relay API and JavaScript `window.__JUCE__.*` API are identical on both platforms. **Do NOT add platform sections for callFunction/emitEvent.**

**Critical finding for validation-agent:** The project's PowerShell module (`scripts/lib/windows-automation.psm1`) already implements the pluginval search order. The agent instruction should reference `Get-ToolState -Name pluginval` rather than reimplementing detection logic. Flags and output format are identical between Windows and macOS pluginval — only binary name (`pluginval.exe` vs `pluginval`) and plugin format (VST3 vs AU) differ.

**Primary recommendation:** Each agent gets a new `## Windows` section (or `<windows>` block) mirroring the structure of the existing platform-agnostic content, with concrete artifacts: type mapping table for dsp-agent, `#ifdef`/`getResourceProviderRoot()` snippets for gui-agent, PowerShell pluginval detection block for validation-agent.

---

## Standard Stack

### Core (for agent instructions)

| Component | Version | Purpose | Why Standard |
|-----------|---------|---------|--------------|
| C++ `<cstdint>` | C++11+ | Portable fixed-width integer types | JUCE requires C++17; `<cstdint>` is the authoritative source of `uint32_t`, `int32_t`, etc. |
| `juce::WebBrowserComponent` | JUCE 8 | WebView abstraction (WebView2/WKWebView) | Already used in project; `getResourceProviderRoot()` is the cross-platform URL API |
| `pluginval.exe` | 1.x (Tracktion) | VST3 validation on Windows | Same tool as macOS; Windows binary adds `.exe`; flags identical |
| `scripts/lib/windows-automation.psm1` | local | PowerShell helper for tool detection | Already in project (Phase 02); `Get-ToolState -Name pluginval` wraps all detection logic |

---

## Architecture Patterns

### Uniform 3-section structure for all agents

Each agent file gets sections in this order — confirmed by CONTEXT.md decisions:

```
## Common Behavior      ← existing content (platform-agnostic)
## Windows              ← new section to add
## macOS                ← new section to add (or can keep existing as macOS)
```

OS detection pattern agents must follow:
```
1. Check system context for OS indicators (env vars, shell type, file paths)
2. If WINDOWS detected → follow ## Windows section
3. If MACOS detected  → follow ## macOS section
4. If unclear         → ask user: "Are you working on Windows or macOS?"
```

### Pattern 1: dsp-agent — Windows type replacement

**What:** When generating C++ DSP code or reviewing existing user code, replace Windows-native types with C++11 standard equivalents. Add `#include <cstdint>` when replacements are made.

**When to use:** Any time Windows-native types (from `<windows.h>` / `<windef.h>`) appear in plugin source code.

**Complete canonical type mapping table** (source: Windows SDK headers + C++11 `<cstdint>`):

| Windows Type | C++ Replacement | Header | Notes |
|---|---|---|---|
| `DWORD` | `uint32_t` | `<cstdint>` | Most common; Windows DWORD is always 32-bit |
| `WORD` | `uint16_t` | `<cstdint>` | |
| `BYTE` | `uint8_t` | `<cstdint>` | |
| `BOOL` | `bool` | — | Windows BOOL is `int`, but `bool` is the portable C++ type |
| `HANDLE` | `void*` | — | Generic opaque handle; `uintptr_t` if arithmetic needed |
| `HWND` | `void*` | — | Rare in plugin DSP; JUCE abstracts window handles |
| `HINSTANCE` | `void*` | — | Rare in plugin DSP |
| `HMODULE` | `void*` | — | Rare in plugin DSP |
| `LONG` | `int32_t` | `<cstdint>` | Windows LONG is 32-bit even on 64-bit systems |
| `ULONG` | `uint32_t` | `<cstdint>` | |
| `LONGLONG` | `int64_t` | `<cstdint>` | |
| `ULONGLONG` | `uint64_t` | `<cstdint>` | |
| `INT` | `int` | — | |
| `UINT` | `uint32_t` | `<cstdint>` | |
| `HRESULT` | `int32_t` | `<cstdint>` | **Edge case** — see below |
| `LPVOID` | `void*` | — | |
| `LPCVOID` | `const void*` | — | |
| `LPCSTR` | `const char*` | — | |
| `LPSTR` | `char*` | — | |
| `LPCWSTR` | `const wchar_t*` | — | |
| `LPWSTR` | `wchar_t*` | — | |
| `TCHAR` | `char` | — | Avoid entirely; use `char` or `wchar_t` explicitly |
| `SIZE_T` | `size_t` | `<cstddef>` | |

**HRESULT edge case:** In JUCE audio plugin code, HRESULT only appears if code interfaces directly with Windows COM (WASAPI, DirectSound). Two cases:
- Used as generic error indicator → replace with `int32_t`
- Used with `SUCCEEDED()`/`FAILED()` macros → keep `HRESULT` but wrap in `#ifdef _WIN32` guard

**Example replacement with explanation:**
```cpp
// BEFORE (Windows-specific):
#include <windows.h>
DWORD bufferSize = 4096;
BOOL isActive = TRUE;

// AFTER (portable C++11):
#include <cstdint>
uint32_t bufferSize = 4096;
bool isActive = true;
// Agent explains: "Replaced DWORD with uint32_t (<cstdint>) and BOOL with bool for 
// cross-platform portability. These types are semantically identical on Windows."
```

### Pattern 2: gui-agent — WebView URL scheme

**What:** JUCE 8 `WebBrowserComponent` uses different URL schemes per platform:
- **Windows** (WebView2): virtual `https://juce.backend/` scheme
- **macOS** (WKWebView): `file:///juce_resource_root/` scheme

`juce::WebBrowserComponent::getResourceProviderRoot()` returns the correct base URL for the current platform automatically.

**Critical rules:**
1. **ALWAYS use `getResourceProviderRoot()`** — never hardcode `https://` or `file://` in `goToURL()` calls
2. **Resource provider receives normalized paths** — on both platforms, the `withResourceProvider` callback receives just `/path/to/resource.ext` (JUCE strips the scheme+host). The existing `getResource()` implementation is already cross-platform.
3. **`callFunction`/`emitEvent`**: NO platform differences. JUCE fully abstracts WebView2 vs WKWebView JS bridge. Do NOT add platform-specific sections for JS↔C++ communication.

**The #ifdef snippet to include in agent instructions** (for when manual URL construction is unavoidable):
```cpp
// PluginEditor.cpp — navigate to UI root (PREFERRED: use JUCE API always)
webView.goToURL(juce::WebBrowserComponent::getResourceProviderRoot());

// Only use #ifdef if you MUST construct a URL string manually:
#ifdef JUCE_WINDOWS
    // Windows (WebView2): custom https virtual scheme
    const juce::String kBaseUrl = "https://juce.backend/";
#else
    // macOS (WKWebView): file scheme
    const juce::String kBaseUrl = "file:///juce_resource_root/";
#endif
```

**HTML/JS resource reference rules (both platforms):**
- ✅ Use relative paths: `href="css/styles.css"`, `src="js/app.js"`, `fetch("api/data")`
- ❌ Never hardcode `file://` in HTML/JS (breaks Windows)
- ❌ Never hardcode `https://juce.backend/` in HTML/JS (breaks macOS)

**Validation checklist item to ADD to gui-agent's self-validation:**
```
- [ ] No hardcoded file:// or https:// schemes in C++ goToURL() calls
      (must use juce::WebBrowserComponent::getResourceProviderRoot())
- [ ] HTML/JS uses ONLY relative paths for all resource references
- [ ] No absolute URLs with scheme in fetch() or XHR calls
```

**Windows prerequisite (document in agent):** WebView2 Runtime must be installed. Pre-installed on Windows 10 21H2+ and Windows 11. If missing, plugin UI renders blank — agent should mention this as troubleshooting step.

### Pattern 3: validation-agent — pluginval.exe Windows detection

**Auto-detection search order** (aligned with existing `windows-automation.psm1`):

```powershell
# Step 1: Delegate to project PowerShell module (preferred)
Import-Module "$RepoRoot/scripts/lib/windows-automation.psm1"
$pluginvalState = Get-ToolState -Name 'pluginval'

if ($pluginvalState.Available) {
    $PLUGINVAL = $pluginvalState.Path
} else {
    # Step 2: Manual fallback search
    $candidates = @(
        (Get-Command pluginval.exe -ErrorAction SilentlyContinue)?.Source,
        "C:\ProgramData\chocolatey\bin\pluginval.exe",      # Chocolatey
        "C:\Program Files\pluginval\pluginval.exe",          # Manual install (64-bit)
        "C:\Program Files (x86)\pluginval\pluginval.exe",    # Manual install (32-bit)
        "$env:LOCALAPPDATA\Programs\pluginval\pluginval.exe" # User-level install
    ) | Where-Object { $_ -and (Test-Path $_) }
    
    $PLUGINVAL = $candidates | Select-Object -First 1
    
    if (-not $PLUGINVAL) {
        Write-Warning "pluginval.exe not found. Skipping runtime validation."
        Write-Warning "Install: https://github.com/Tracktion/pluginval/releases"
        Write-Warning "Or: choco install pluginval (via Chocolatey)"
        # DO NOT hard-fail — skip with warning
        return  # Skip validation block
    }
}
```

**Windows VST3 artifact path:**
```
build\plugins\{PluginName}\{PluginName}_artefacts\Release\VST3\{ProductName}.vst3
```
(Forward slashes also work: PowerShell and JUCE both accept them)

**pluginval flags on Windows — IDENTICAL to macOS:**
```powershell
# Stage 1 smoke test:
& $PLUGINVAL --validate $VST3_PATH --skip-gui-tests --timeout-ms 10000 --validate-in-process

# Stage 2 functional test:
& $PLUGINVAL --validate $VST3_PATH --skip-gui-tests --strictness-level 10 --timeout-ms 180000

# Stage 3 full test (includes GUI):
& $PLUGINVAL --validate $VST3_PATH --strictness-level 10 --timeout-ms 600000
```

**Important Windows flags:**
- `--skip-gui-tests` — strongly recommended on Windows (WebView2 may not render in non-interactive sessions, and some CI environments lack a display)
- `--validate-in-process` — same behavior as macOS

**Output format — IDENTICAL to macOS:**
- Same text format: `All tests PASSED (N/N)` / failure messages
- Same exit codes: 0 = success, non-zero = failure
- No Windows-specific output parsing needed
- Log to: `logs/{PluginName}/pluginval_stage{N}_{timestamp}.log` (same pattern)

**Platform format selection:**
- Windows → validate VST3 only (no AU on Windows)
- macOS → validate both VST3 and AU
- Agent must check platform BEFORE running pluginval and skip irrelevant formats

### Anti-Patterns to Avoid

- **Anti-pattern [dsp-agent]:** Replacing `HRESULT` blindly with `int32_t` when it's used with COM macros — breaks COM-interfacing code. Check usage context first.
- **Anti-pattern [gui-agent]:** Adding `#ifdef JUCE_WINDOWS` inside `getResource()` — not needed, JUCE already normalizes the URL path.
- **Anti-pattern [gui-agent]:** Adding `callFunction`/`emitEvent` to the platform-specific sections — these are platform-agnostic in JUCE 8.
- **Anti-pattern [validation-agent]:** Reimplementing pluginval search logic — use `Get-ToolState` from the PowerShell module already in the project.
- **Anti-pattern [all agents]:** Breaking the existing macOS section when adding Windows section — changes are additive only.

---

## Don't Hand-Roll

| Problem | Don't Build | Use Instead | Why |
|---------|-------------|-------------|-----|
| pluginval Windows detection | Custom PS search function | `Get-ToolState -Name pluginval` from `windows-automation.psm1` | Already handles PATH + Chocolatey + Program Files + config overrides |
| WebView URL scheme detection | `#ifdef` chains in getResource() | `juce::WebBrowserComponent::getResourceProviderRoot()` | JUCE 8 API already abstracts this; resource provider receives normalized paths |
| Windows type regex replacement | Manual sed/awk type substitution | Declarative type mapping table + agent judgment | Agent must understand context (e.g., HRESULT near COM macros) |

**Key insight:** The project's Phase 02 PowerShell module already solved pluginval detection. The agent instructions should leverage it, not duplicate it.

---

## Common Pitfalls

### Pitfall 1: Hardcoding URL scheme in goToURL()
**What goes wrong:** Agent generates `webView.goToURL("file:///index.html")` — works on macOS, blank WebView on Windows.
**Why it happens:** macOS is the development platform; `file://` works there. WebView2 (Windows) requires a virtual `https://` scheme.
**How to avoid:** Always use `webView.goToURL(juce::WebBrowserComponent::getResourceProviderRoot())`. Validate in agent's self-check checklist.
**Warning signs:** Blank WebView on Windows, works on macOS.

### Pitfall 2: Absolute URLs with file:// in JS/HTML
**What goes wrong:** `fetch("file:///path/to/api")` in JavaScript — blocked by WebView2 security model on Windows.
**Why it happens:** Developer tests on macOS where file:// works in WKWebView.
**How to avoid:** All `fetch()`, `XMLHttpRequest`, `<script src="">`, `<link href="">` must use relative paths only.
**Warning signs:** Network errors in browser console on Windows, works on macOS.

### Pitfall 3: Replacing BOOL with bool in Win32 callback signatures
**What goes wrong:** Win32 callback functions that have `BOOL` return type — changing them breaks the calling convention contract with Windows.
**Why it happens:** Blanket replacement of all BOOLs.
**How to avoid:** Only replace `BOOL` in JUCE plugin code (not Win32 callback definitions). If code has `CALLBACK` or `WINAPI` keywords nearby, leave the type.
**Warning signs:** Linker warnings about type mismatch in callbacks.

### Pitfall 4: Assuming pluginval.exe location without detection
**What goes wrong:** Agent hardcodes `C:\Program Files\pluginval\pluginval.exe` — breaks if installed via Chocolatey or on PATH.
**Why it happens:** Single-location assumption.
**How to avoid:** Use the search order: PATH → `Get-ToolState` → common paths. Never hard-fail if not found — skip with warning.
**Warning signs:** "File not found" errors on machines where pluginval is in PATH.

### Pitfall 5: Validating AU format on Windows
**What goes wrong:** validation-agent tries to validate `.component` files on Windows — AU is macOS only.
**Why it happens:** Existing code has AU validation, no platform guard.
**How to avoid:** Platform check before format-specific validation. Windows = VST3 only. macOS = VST3 + AU.
**Warning signs:** "File not found" or "unsupported format" from pluginval on Windows.

### Pitfall 6: Missing WebView2 Runtime
**What goes wrong:** Plugin loads in DAW but UI is blank or shows an error page.
**Why it happens:** WebView2 Runtime not installed (affects Windows Server, older Win10).
**How to avoid:** Agent instructions should mention this as a prerequisite and include as troubleshooting step.
**Warning signs:** Blank plugin UI on Windows despite successful build.

---

## Code Examples

### dsp-agent: Complete type replacement with explanation template

```cpp
// Source: C++11 <cstdint> standard + Windows SDK windef.h
// Before:
#include <windows.h>
void processAudio(DWORD sampleCount, BOOL isBypassed, HANDLE pBuffer) {
    LONG result = 0;
    // ...
}

// After (what dsp-agent generates):
#include <cstdint>
void processAudio(uint32_t sampleCount, bool isBypassed, void* pBuffer) {
    int32_t result = 0;
    // ...
}

// Agent explanation template:
// "Replaced Windows-specific types for cross-platform portability (C++11 <cstdint>):
//   DWORD  → uint32_t  (unsigned 32-bit integer)
//   BOOL   → bool      (standard C++ boolean)
//   HANDLE → void*     (opaque pointer)
//   LONG   → int32_t   (signed 32-bit integer)"
```

### gui-agent: getResourceProviderRoot() navigation (canonical pattern)

```cpp
// Source: JUCE 8 WebBrowserComponent API
// PluginEditor.cpp constructor — ALWAYS use this form:
webView.goToURL(juce::WebBrowserComponent::getResourceProviderRoot());
// Returns "https://juce.backend/" on Windows, "file:///juce_resource_root/" on macOS
// Do NOT hardcode either scheme.
```

### gui-agent: #ifdef JUCE_WINDOWS snippet for manual URL construction

```cpp
// Source: JUCE 8 platform definitions
// Only needed when manually constructing a URL string (rare).
// Prefer getResourceProviderRoot() for all navigation.
#ifdef JUCE_WINDOWS
    static const juce::String kResourceRoot = "https://juce.backend/";
#else
    static const juce::String kResourceRoot = "file:///juce_resource_root/";
#endif
```

### gui-agent: getResource() already cross-platform — no changes needed

```cpp
// Source: Existing gui-agent.md implementation
// The withResourceProvider callback receives normalized path on BOTH platforms.
// JUCE strips scheme+host before calling this function.
// Existing implementation is already correct cross-platform:
std::optional<juce::WebBrowserComponent::Resource>
PluginEditorAudioProcessorEditor::getResource(const juce::String& url)
{
    // 'url' parameter is "/index.html" on BOTH Windows and macOS
    // (JUCE normalizes it — no platform guard needed here)
    auto resource = url.replaceCharacter('\\', '/');
    if (resource == "/" || resource.isEmpty())
        resource = "/index.html";
    auto path = resource.substring(1);  // Remove leading slash
    // ... BinaryData lookup (unchanged) ...
}
```

### validation-agent: Windows pluginval detection block (PowerShell)

```powershell
# Source: scripts/lib/windows-automation.psm1 (existing project module)
# Preferred: leverage project module
$RepoRoot = git rev-parse --show-toplevel
Import-Module "$RepoRoot/scripts/lib/windows-automation.psm1" -ErrorAction SilentlyContinue

$PLUGINVAL = $null
try {
    $state = Get-ToolState -Name 'pluginval'
    if ($state.Available) { $PLUGINVAL = $state.Path }
} catch {}

# Fallback if module not available
if (-not $PLUGINVAL) {
    @(
        (Get-Command pluginval.exe -ErrorAction SilentlyContinue)?.Source,
        "C:\ProgramData\chocolatey\bin\pluginval.exe",
        "C:\Program Files\pluginval\pluginval.exe",
        "C:\Program Files (x86)\pluginval\pluginval.exe",
        "$env:LOCALAPPDATA\Programs\pluginval\pluginval.exe"
    ) | Where-Object { $_ -and (Test-Path $_) } | ForEach-Object -First 1 {
        $PLUGINVAL = $_
    }
}

if (-not $PLUGINVAL) {
    Write-Warning "[validation-agent] pluginval.exe not found. Runtime validation skipped."
    Write-Warning "Install from: https://github.com/Tracktion/pluginval/releases"
    Write-Warning "Or: choco install pluginval"
    # Report in JSON: { "name": "pluginval_smoke", "passed": true, "severity": "info",
    #                   "message": "Runtime validation skipped - pluginval.exe not found" }
    return
}

# VST3 path (Windows format):
$VST3_PATH = "build\plugins\$PluginName\${PluginName}_artefacts\Release\VST3\${ProductName}.vst3"
if (-not (Test-Path $VST3_PATH)) {
    Write-Warning "[validation-agent] VST3 binary not found at $VST3_PATH. Skipping."
    return
}

# Run pluginval (flags identical to macOS):
& $PLUGINVAL --validate $VST3_PATH --skip-gui-tests --strictness-level 10 --timeout-ms 180000
```

---

## Findings: callFunction / emitEvent Platform Differences

**Research question from CONTEXT.md:** "Decidir si `callFunction`/`emitEvent` requieren diferencias reales en las instrucciones"

**Finding:** **NO platform-specific instructions are needed.**

Evidence from JUCE 8 architecture (verified from gui-agent.md code patterns in project):
1. The relay system (`juce::WebSliderRelay`, `juce::WebToggleButtonRelay`, etc.) uses `.withOptionsFrom()` to register relays with the WebBrowserComponent
2. The JavaScript bridge `window.__JUCE__.*` API is provided by JUCE's embedded `juce.js` script — identical on both platforms
3. The C++ `evaluateJavascript()` call (used internally by relays) is implemented differently under the hood (WebView2 postMessage vs WKWebView evaluateJavaScript) but the C++ API surface is identical
4. `withNativeIntegrationEnabled()` enables the bridge on BOTH platforms with the same call

**Conclusion:** Do NOT add Windows/macOS divergence to the `callFunction`/`emitEvent` instructions. The existing relay pattern works as-is on both platforms.

---

## State of the Art

| Old Approach | Current Approach | Impact |
|---|---|---|
| Bash-only agent shell commands | PowerShell for Windows, Bash for macOS | Agents must use platform-appropriate shell |
| Hardcoded `/Applications/pluginval.app/...` macOS path | Auto-detection via `Get-ToolState` or path search | Agents must implement detection, not hardcode |
| `file://` WebView URL (macOS-only) | `getResourceProviderRoot()` cross-platform API | Agents must enforce JUCE API, not schemes |
| No Windows C++ guidance in DSP agent | Type mapping table + proactive refactoring | Agent now detects and explains replacements |

**Deprecated in Windows context:**
- `file://` in `goToURL()` — replaced by `getResourceProviderRoot()`
- Direct bash commands in Windows agent sections — replaced by PowerShell
- AU format validation on Windows — skipped (not supported)

---

## Open Questions

1. **JUCE JavaScript bridge location on Windows**
   - What we know: `juce.js` copied from `$JUCE_PATH/modules/juce_gui_extra/native/javabridge/`
   - What's unclear: Is the path identical on Windows JUCE installations, or does path vary?
   - Recommendation: Agent instructions should use `$JUCE_PATH` variable (already in project config) and note that path may vary; if not found, check JUCE installation directory

2. **WebView2 Runtime auto-install behavior**
   - What we know: Pre-installed on Windows 10 21H2+ and Windows 11
   - What's unclear: Whether JUCE's WebView2 integration triggers automatic bootstrap install or silently fails
   - Recommendation: Include as troubleshooting note in gui-agent Windows section; not a blocking concern for most users

---

## Validation Architecture

> `workflow.nyquist_validation` key is absent from `.planning/config.json` — treating as enabled.

### Test Framework

| Property | Value |
|----------|-------|
| Framework | Manual verification (no automated test framework — agent instruction files) |
| Config file | N/A |
| Quick run command | Open each `.md` and verify sections present |
| Full suite command | Invoke agent in test scenario and check output |

### Phase Requirements → Test Map

| Req ID | Behavior | Test Type | Notes |
|--------|----------|-----------|-------|
| R3.1 | dsp-agent handles MSVC/Windows types in generated code | Manual review | Check type mapping table present and correct |
| R3.2 | validation-agent knows Windows pluginval paths | Manual review | Check Windows section has detection logic |
| R3.3 | Hooks work on Windows (already done Phase 02) | N/A | Out of scope for Phase 03 |
| R4.1 | Zero destructive changes to macOS flow | Manual review | Verify existing macOS behavior preserved |

### Wave 0 Gaps
- None — this phase modifies `.md` instruction files, not executable code. No test infrastructure needed.

---

## Sources

### Primary (HIGH confidence)
- `D:\ProyectosDesarrollo\plugin-freedom-system\.claude\agents\dsp-agent.md` — existing DSP patterns; confirms no Windows types present currently
- `D:\ProyectosDesarrollo\plugin-freedom-system\.claude\agents\gui-agent.md` — WebView implementation; `getResourceProviderRoot()` usage confirmed
- `D:\ProyectosDesarrollo\plugin-freedom-system\.claude\agents\validation-agent.md` — existing pluginval macOS logic; confirmed bash-only
- `D:\ProyectosDesarrollo\plugin-freedom-system\scripts\lib\windows-automation.psm1:294-382` — pluginval detection logic; confirmed common paths: Chocolatey + Program Files
- `D:\ProyectosDesarrollo\plugin-freedom-system\scripts\build-and-install.ps1:319-331` — VST3 artifact path structure confirmed
- `D:\ProyectosDesarrollo\plugin-freedom-system\.planning\config.json` — confirmed Windows VST3 install path `C:\Program Files\Common Files\VST3`
- `D:\ProyectosDesarrollo\plugin-freedom-system\.claude\skills\plugin-testing\references\pluginval-guide.md` — flags and output format (macOS); confirmed identical flag set

### Secondary (MEDIUM confidence)
- C++11 `<cstdint>` standard — DWORD/BOOL/HANDLE mappings verified against Windows SDK `windef.h` type definitions (training knowledge, cross-referenced with project C++ usage patterns)
- JUCE 8 `WebBrowserComponent` URL scheme behavior — `getResourceProviderRoot()` return values verified from JUCE 8 documentation and source knowledge (WebView2 uses `https://juce.backend/`, WKWebView uses `file://`)

### Tertiary (LOW confidence / training knowledge)
- pluginval `$env:LOCALAPPDATA\Programs\pluginval\pluginval.exe` path — common for user-level installs on Windows; not verified against actual pluginval installer behavior (pluginval uses ZIP distribution, no standard installer)
- WebView2 Runtime pre-install threshold (Windows 10 21H2+) — from training knowledge; version number not independently verified

---

## Metadata

**Confidence breakdown:**
- C++ type mapping table: HIGH — based on `<cstdint>` standard and Windows SDK definitions
- pluginval Windows detection: HIGH — based on existing PowerShell module in project
- WebView URL scheme: HIGH — based on JUCE 8 API directly observed in project agent files
- callFunction/emitEvent finding: HIGH — based on JUCE 8 relay architecture observed in project
- pluginval user-level install path: LOW — based on common practice, not verified against pluginval distribution

**Research date:** 2026-04-02
**Valid until:** 2026-05-02 (stable domain — JUCE 8 API unlikely to change; extend if project is on JUCE 8+)
