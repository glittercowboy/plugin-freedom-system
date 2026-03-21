# Parameter Specification: FAT - 808 Bass Processor

**CRITICAL CONTRACT:** This specification is immutable during implementation.
Parameter IDs, types, ranges, and defaults defined here are the source of truth
for Stage 1 (Shell), Stage 2 (DSP), and Stage 3 (GUI). Do NOT modify after
implementation begins.

**Promoted from:** parameter-spec-draft.md
**Finalized by:** UI mockup v2 finalization (ui-mockup skill)
**Generated date:** 2026-03-20

---

## Total Parameter Count

**Total APVTS parameters:** 5

**Non-parameter state (not in APVTS):** 1
- `wav_path` — persisted via getStateInformation / setStateInformation

---

## Parameter Definitions

### attack
- **APVTS ID:** `attack`
- **Type:** Float
- **Range:** 0.001 to 0.5 (seconds)
- **Default:** 0.02 (20 ms)
- **Skew Factor:** linear
- **Display:** multiply by 1000 for ms display (e.g. 0.02 → "20.0ms")
- **UI Control:** Rotary knob, far-left position, green arc (#39ff14)
- **DSP Usage:** Amplitude envelope attack time for loaded WAV sample

### release
- **APVTS ID:** `release`
- **Type:** Float
- **Range:** 0.001 to 2.0 (seconds)
- **Default:** 0.05 (50 ms)
- **Skew Factor:** linear
- **Display:** multiply by 1000 for ms if < 1.0s, else show seconds with 2dp
- **UI Control:** Rotary knob, second from left, green arc (#39ff14)
- **DSP Usage:** Amplitude envelope release time for loaded WAV sample

### width
- **APVTS ID:** `width`
- **Type:** Float
- **Range:** -1.0 to 1.0
- **Default:** 0.0 (center — original sample unchanged)
- **Skew Factor:** linear
- **Display:** multiply by 100, show as percentage with sign ("+50%", "-25%", "0%")
- **UI Control:** Rotary knob, center position, cyan arc (#00d4ff), bidirectional
  (center of arc = 12 o'clock at value 0.0)
- **DSP Usage:** Stereo width processing
  - -1.0 = mono collapse
  -  0.0 = original (bypass)
  - +1.0 = maximum stereo width
  - Character TBD: mid/side processing preferred

### distortion
- **APVTS ID:** `distortion`
- **Type:** Float
- **Range:** 0.0 to 1.0
- **Default:** 0.0 (clean)
- **Skew Factor:** linear
- **Display:** multiply by 100, show as integer percentage ("0%" to "100%")
- **UI Control:** Rotary knob, second from right, amber arc (#ff8c00)
- **DSP Usage:** Harmonic saturation amount
  - 0.0 = clean (bypass)
  - 1.0 = heavy saturation
  - Character TBD: soft clip preferred for warmth

### sub_boost
- **APVTS ID:** `sub_boost`
- **Type:** Float
- **Range:** 0.0 to 12.0 (dB)
- **Default:** 0.0 (flat)
- **Skew Factor:** linear
- **Display:** show with 1 decimal place and "dB" suffix ("0.0dB", "6.0dB")
- **UI Control:** Rotary knob, far-right position, green arc (#39ff14)
- **DSP Usage:** Low-frequency shelf or bell boost at approximately 40–80 Hz
  - Frequency center TBD: fixed shape in v1 (~60 Hz suggested)
  - 0.0 dB = flat (bypass)

---

## Non-Parameter State

### wav_path
- **Type:** String
- **Description:** Absolute filesystem path to the loaded WAV file
- **Persistence:** Saved and restored via getStateInformation / setStateInformation
  using juce::ValueTree property (NOT an APVTS parameter)
- **UI effect:** When restored, processor notifies editor which calls
  `window.juceMessageReceived('{"type":"sampleLoaded","filename":"<name>"}')` to
  update the filename display in the WebView

---

## Implementation Notes

- Parameters are added to APVTS in Stage 1 (Shell) in the exact order listed above
- Parameter IDs in `juce::AudioProcessorValueTreeState::ParameterLayout` must match
  the **APVTS ID** strings exactly (case-sensitive)
- Relay constructor strings in PluginEditor.cpp must match APVTS IDs exactly:
  `"attack"`, `"release"`, `"width"`, `"distortion"`, `"sub_boost"`
- Plugin is monophonic — single voice only, no pitch shifting in v1
- Width parameter at center (0.0) must produce identical output to bypass (no processing artifacts)
- Sub boost frequency center is a design decision for Stage 2 (DSP), not locked here
