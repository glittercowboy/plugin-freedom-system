# CUT Notes

## Status
- **Current Status:** 📦 Installed
- **Version:** 1.0.0
- **Type:** Audio Effect (Bus Dynamics)

## Lifecycle Timeline

- **2026-02-16:** Ideated — creative brief and parameter spec created
- **2026-02-16 (Stage 0):** Research & planning complete (complexity 3.2, phase-based)
- **2026-02-16 (Stage 1):** Foundation + shell — 1 parameter (CUT), build verified
- **2026-02-16 (Stage 2):** DSP — WaveShaper + Expander + DryWetMixer, pluginval PASS
- **2026-02-16 (Stage 3):** GUI — WebView one-knob interface, black on white
- **2026-02-16 (v1.0.0):** Installed to system folders

## Known Issues

None

## Additional Notes

One-knob drum bus shaper. Bakes in a specific overdrive + expander preset into a single Dry/Wet (CUT) knob.

**Signal chain (fixed, not user-adjustable):**
Overdrive (0dB drive, -1dB output, 20kHz tone) → Expander (-50dB threshold, 0.80:1 ratio, -10dB makeup, soft clip, 1.0 knee, 0ms attack, 98ms release, peak) → Dry/Wet blend

**Parameters:** CUT (0.0–1.0, linear) — dry/wet blend of the full chain

**Use case:** Drum bus. Makes drums hit hard and clean.

**UI:** One giant black canvas knob on white background, "CUT" label bottom-left, 400×400px, no meters.

**Build:** Plugin-level standalone build (plugins/CUT/build/). CMake flag required:
`-DCMAKE_CXX_FLAGS="-I/Library/Developer/CommandLineTools/SDKs/MacOSX.sdk/usr/include/c++/v1"`

**Installation locations:**
- `~/Library/Audio/Plug-Ins/VST3/CUT.vst3`
- `~/Library/Audio/Plug-Ins/Components/CUT.component`
