# VocalFlow - Parameter Specification

**Status:** 🔒 Locked (immutable contract for implementation)
**Created:** 2026-02-14
**UI Version:** v1

## Total Parameter Count

**Total:** 4 parameters

## Parameter Definitions

### SMOOTHE

- **Parameter ID:** `SMOOTHE`
- **Type:** Float
- **Range:** 0.0 to 1.0
- **Default:** 0.3
- **Skew Factor:** Linear (1.0)
- **Unit:** (normalized)
- **UI Control:** Rotary knob, labeled "Smoothe"
- **Value Display:** 0–100%
- **DSP Usage:** Macro knob controlling dynamic resonance suppression. Simultaneously scales suppression depth (0–12 dB attenuation), detector sensitivity (threshold), and time constants (attack/release). Frequency detection weighted toward vocal problem areas (1–8 kHz harshness, 200–400 Hz muddiness). At 0 = fully bypassed; at 1 = maximum correction.
- **Automation:** Supported
- **MIDI Learn:** Not implemented

### UPCOMP

- **Parameter ID:** `UPCOMP`
- **Type:** Float
- **Range:** 0.0 to 1.0
- **Default:** 0.3
- **Skew Factor:** Linear (1.0)
- **Unit:** (normalized)
- **UI Control:** Rotary knob, labeled "Upward Comp"
- **Value Display:** 0–100%
- **DSP Usage:** Macro knob for upward compression (expand-below-threshold). As value increases, threshold lowers, ratio increases (~1.2:1 at low values, ~2.5:1 at high values), and makeup gain adjusts automatically. Goal: bring quiet vocal phrases up to match louder ones for consistent delivery.
- **Automation:** Supported
- **MIDI Learn:** Not implemented

### DRIVE

- **Parameter ID:** `DRIVE`
- **Type:** Float
- **Range:** 0.0 to 1.0
- **Default:** 0.5
- **Skew Factor:** Linear (1.0)
- **Unit:** (normalized)
- **UI Control:** Rotary knob, labeled "Drive"
- **Value Display:** 0–100%
- **DSP Usage:** Combined output gain + soft saturation. Lower half (0.0–0.5): clean output trim from -12 dB to unity (0 dB). Upper half (0.5–1.0): unity gain with increasing soft-knee saturation/waveshaping; even-order harmonics dominant for warm character. At 0.5 = unity gain, clean signal.
- **Automation:** Supported
- **MIDI Learn:** Not implemented

### ROOM

- **Parameter ID:** `ROOM`
- **Type:** Float
- **Range:** 0.0 to 1.0
- **Default:** 0.2
- **Skew Factor:** Linear (1.0)
- **Unit:** (normalized)
- **UI Control:** Rotary knob, labeled "Room"
- **Value Display:** 0–100%
- **DSP Usage:** Natural room reverb macro. Simultaneously controls wet/dry blend (0% to ~25% wet at max), pre-delay (0–20 ms), and decay time (0.3–1.2 s). Character: focused early reflections, fast decay, natural small room. Tuned for vocals — not lush or washy. At 0 = fully dry.
- **Automation:** Supported
- **MIDI Learn:** Not implemented

## Implementation Notes

### APVTS Declaration (PluginProcessor.cpp)

```cpp
juce::AudioProcessorValueTreeState::ParameterLayout createParameterLayout()
{
    std::vector<std::unique_ptr<juce::RangedAudioParameter>> params;

    auto addMacroParam = [&](const char* id, const char* name, float defaultVal) {
        params.push_back(std::make_unique<juce::AudioParameterFloat>(
            juce::ParameterID(id, 1),
            name,
            juce::NormalisableRange<float>(0.0f, 1.0f, 0.01f, 1.0f),
            defaultVal
        ));
    };

    addMacroParam("SMOOTHE", "Smoothe",     0.3f);
    addMacroParam("UPCOMP",  "Upward Comp", 0.3f);
    addMacroParam("DRIVE",   "Drive",       0.5f);
    addMacroParam("ROOM",    "Room",        0.2f);

    return { params.begin(), params.end() };
}
```

### Signal Chain Order

```
Input → [SMOOTHE] → [UPCOMP] → [DRIVE] → [ROOM] → Output
```

Processing must occur in this exact order.

## Contract Rules

This parameter specification is **immutable** during implementation stages:

- ✅ Stage 1 (Foundation) reads this file to generate APVTS
- ✅ Stage 2 (DSP) reads this file to implement audio processing
- ✅ Stage 3 (GUI) uses this file to verify parameter binding

If parameter changes are needed after implementation begins:
1. Use `/improve` workflow for versioned modifications
2. Update parameter-spec.md with version history
3. Create migration strategy for existing presets

## Version History

- **v1 (2026-02-14):** Initial specification — 4 macro knobs (Smoothe, UpComp, Drive, Room)
