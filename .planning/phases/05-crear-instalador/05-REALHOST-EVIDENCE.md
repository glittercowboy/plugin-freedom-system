# Phase 05 Real-Host Evidence

**Date:** 2026-04-03
**Run type:** Real host, non-dry-run
**Outcome:** Blocked during JUCE provisioning
**Exit code:** 1

## Isolation

- Disposable checkout: `git worktree add --detach .codex-temp\phase05-realhost HEAD`
- Worktree path: `D:\ProyectosDesarrollo\plugin-freedom-system\.codex-temp\phase05-realhost`
- Source revision used for the run: `b347e09` (`docs: add phase 05-03 summary`)

## Host

- OS: `Windows 10 Pro 25H2` (`10.0.26200.8037`, build `26200.8037`)
- Machine: `DESKTOP-ONVB1PV`
- User: `Facu`
- PowerShell: `C:\Program Files\PowerShell\7\pwsh.exe`

## Exact Installer Command

```powershell
& 'C:\Program Files\PowerShell\7\pwsh.exe' -NoProfile -File .\scripts\install.ps1 -NonInteractive -PluginName RealHostBootstrap0504 -CompanyName RealHostLab -PluginType Effect
```

## Dependency State Before Run

- Git already present: `git version 2.47.1.windows.1`
- CMake already present: `cmake version 4.2.1`
- Visual Studio C++ toolchain already present: `VisualStudio/17.13.6+35931.197`
- JUCE missing at the installer's default Windows path: `C:\SDKs\JUCE`

## Observed Execution

The installer started a real non-dry-run bootstrap in the disposable worktree and progressed through the early preflight steps:

```text
==> Bootstrapping RealHostBootstrap0504 on Windows
[INFO] Windows sharing uses Codex junctions, Copilot config updates, and Gemini probing.
==> Git preflight
[OK] Git preflight already satisfied.
==> CMake preflight
[OK] CMake preflight already satisfied.
==> Build toolchain preflight
[OK] Build toolchain already satisfied.
==> JUCE preflight
```

Because JUCE was absent, the installer attempted to create the protected parent directory before cloning JUCE:

```text
[WARN] Elevation requested: C:\Program Files\PowerShell\7\pwsh.exe -NoProfile -Command New-Item -ItemType Directory -Path 'C:\SDKs' -Force | Out-Null
```

That elevation step did not complete. Windows returned:

```text
[ERR] JUCE preflight failed: This command cannot be run due to the error: An error occurred trying to start process 'C:\Program Files\PowerShell\7\pwsh.exe' with working directory 'D:\ProyectosDesarrollo\plugin-freedom-system\.codex-temp\phase05-realhost'. El usuario ha cancelado la operación.
```

The error originates from the Windows elevation path in [`scripts/install.ps1`](../../../scripts/install.ps1), where `Request-Elevation` calls `Start-Process -Verb RunAs -Wait -PassThru`.

## Final Validation Result

- Real non-dry-run bootstrap status: failed
- Failure point: `JUCE preflight`
- `setup-sharing.ps1`: not reached
- Plugin scaffold generation: not reached
- Final preset validation: not reached
- Final `cmake --preset windows-vs2022` result: not executed because the run terminated before the scaffold and configure phases

## Evidence Conclusion

This phase now has real-host evidence for the installer's non-dry-run path, but the result is a blocked bootstrap rather than a successful end-to-end validation. The blocker is concrete: on a host without `C:\SDKs\JUCE`, the installer needs an elevated Windows step to create `C:\SDKs`, and that elevation was canceled, so no honest report can claim successful provisioning, scaffolding, sharing, or final CMake configure on this host.
