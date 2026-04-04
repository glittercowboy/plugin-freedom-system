## Summary

This PR delivers the Windows-support milestone for Plugin Freedom System.

It brings the repo from a macOS-only workflow to a Windows-capable workflow with PowerShell automation, Windows-aware build/install validation, cross-platform workspace scaffolding, and milestone closure evidence.

## What Changed

- Added Windows-oriented automation helpers and PowerShell entrypoints for build/install flows.
- Added and refined cross-platform CMake configuration and presets for Windows and macOS.
- Added Windows validation coverage for GainKnob, including a real-host Ableton Live 12 checkpoint.
- Fixed a host-discovered DSP regression in GainKnob where the default centered pan attenuated the signal instead of remaining unity-gain.
- Extended the installer/bootstrap flow so generated plugin workspaces can be shared and used autonomously across agent tools.
- Added planning, verification, and milestone audit artifacts covering phases 01, 02, 05, 06, 07, and 08.

## Validation

- Windows configure/build/install/pluginval workflow documented and captured in phase artifacts.
- Real DAW validation captured for GainKnob on Windows in Ableton Live 12.
- Installer/bootstrap flow validated through real-host evidence and final configure completion.

## Known Limitation

- macOS runtime non-regression was not executed on hardware and is explicitly recorded as a waiver, not as completed runtime proof.

## Review Notes

- The PR is large because local `main` was already ahead of `origin/main` with the milestone history.
- The branch was cleaned of local-only config noise before opening the PR, but the upstream diff still includes previously accumulated history from local `main`, including `HarmInt` work that is not strictly part of the Windows milestone.
- If you prefer, I can split the Windows milestone into a narrower follow-up PR with a rebased/cherry-picked history.
