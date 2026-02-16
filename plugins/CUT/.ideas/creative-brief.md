# CUT - Creative Brief

## Concept

A one-knob drum bus shaper that bakes in a specific "perfect preset" combining Logic Pro's Overdrive and Expander plugins into a single Dry/Wet control. No parameters to tweak — just blend in the processing. The result: drums that hit hard and clean, cutting through a mix without mud.

## Signal Chain (baked-in, fixed)

```
Input → Overdrive → Expander → Dry/Wet Blend → Output
```

### Overdrive (first in chain)
- Drive: 0 dB
- Output: -1.0 dB
- Tone: 20,000 Hz

Role: Subtle harmonic coloring / soft clipper. Unity gain through the overdrive circuit — not adding saturation aggressively, just imparting character and gentle soft clipping.

### Expander (second in chain)
- Threshold: -50.0 dB
- Ratio: 0.80:1
- Gain: -10.0 dB
- Output Clip: SOFT
- Knee: 1.0
- Attack: 0.0 ms
- Release: 98.0 ms
- Mode: Peak

Role: Gentle downward expander — cleans up the noise floor, shapes transient tails. Instant attack with ~100ms release creates tightness without audible pumping. Soft output clip keeps dynamics in check.

### Combined Effect
The two processors together act as a drum bus tightener: harmonic warmth from the overdrive stage + dynamic cleanup from the expander. The result is drums that feel more present, punchy, and defined in a mix.

## Controls

| Parameter | Type | Range | Description |
|-----------|------|-------|-------------|
| CUT | Knob | 0.0 – 1.0 | Dry/Wet blend. 0 = fully dry, 1 = fully processed |

No other user-facing controls. All DSP values are fixed.

## Use Case

**Target:** Drum bus
**Goal:** Make drums hit hard and clean — cut through the mix without muddiness
**Workflow:** Insert on drum bus, dial in CUT to taste

## UI Vision

- **Layout:** One giant knob, centered
- **Label:** "CUT" in bottom-left corner
- **Color palette:** Black knob, white background
- **Aesthetic:** Minimal, bold, utilitarian — no meters, no waveforms, no visual clutter
- **Feel:** Confident. One tool. One job.

## Plugin Identity

- **Name:** CUT
- **Type:** Effect (VST3/AU)
- **Format:** Stereo in/out
- **Category:** Dynamics / Bus Processing

## Reference Aesthetic

Think of a piece of studio outboard with no labels except the unit name. Functional. Intentional. The kind of tool that sits on every session without asking for attention.
