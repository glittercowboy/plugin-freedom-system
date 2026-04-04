---
plugin: GainKnob
date: 2026-04-03
problem_type: dsp_issue
component: juce_dsp
symptoms:
  - Plugin loads correctly in Ableton Live 12 but reduces output level with default settings
  - Inserting the plugin on a channel drops peaks from approximately -5 dB to -7 dB without touching any knob
  - GAIN, PAN, and FILTER controls respond, but the default state is not audibly transparent
root_cause: algorithm_choice
juce_version: 8.0.12
resolution_type: code_fix
severity: moderate
tags: [gain, pan, unity-gain, default-state, utility-plugin, ableton]
---

# Troubleshooting: Unity Gain Lost At Center Pan In GainKnob

## Problem
`GainKnob` behaved like a transparent utility plugin in the UI, but its default audio path was not neutral. In Ableton Live 12, inserting the plugin on a channel without touching any control caused a small but audible level drop.

## Environment
- JUCE Version: 8.0.12
- Affected file: `plugins/GainKnob/Source/PluginProcessor.cpp`
- Reported during: Phase 08 cross-validation on Windows
- Host evidence: Ableton Live 12

## Symptoms
- Plugin loads and renders correctly
- All three controls (`GAIN`, `PAN`, `FILTER`) work
- With default parameters (`GAIN=0 dB`, `PAN=0`, `FILTER=0`), the signal is attenuated
- User report: peaks moved from about `-5 dB` to `-7 dB` immediately after insertion

## Root Cause
The `PAN` control used a constant-power pan law:

```cpp
float panRadians = (panNormalized * 0.25f + 0.25f) * juce::MathConstants<float>::pi;
float leftGain = std::cos(panRadians) * gainLinear;
float rightGain = std::sin(panRadians) * gainLinear;
```

At `PAN=0`, both channels were scaled by approximately `0.707`, which is `-3 dB` per side. That behavior is valid for some pan laws, but it is the wrong default for a utility plugin expected to be transparent when all controls are centered.

## Solution
Replace the constant-power center behavior with a unity-gain balance law:

```cpp
float panNormalized = juce::jlimit(-1.0f, 1.0f, panPercent / 100.0f);

float leftGain = gainLinear;
float rightGain = gainLinear;

if (panNormalized < 0.0f)
    rightGain *= (1.0f + panNormalized);
else if (panNormalized > 0.0f)
    leftGain *= (1.0f - panNormalized);
```

This keeps the default state transparent:
- `PAN=0` -> left `1.0`, right `1.0`
- `PAN=-100` -> left `1.0`, right `0.0`
- `PAN=+100` -> left `0.0`, right `1.0`

## Why This Works
For a utility effect, the neutral preset must preserve the incoming level exactly unless the user intentionally modifies it.

Constant-power panning is useful when moving a mono source across a stereo field, but it should not be used here when:
- the plugin defaults to center pan
- the plugin is inserted on an already-balanced stereo track
- the expected neutral state is "no audible change"

The balance-law approach preserves unity gain at the center and only attenuates the opposite side as the control moves away from zero.

## Verification
- Code updated in `plugins/GainKnob/Source/PluginProcessor.cpp`
- `cmake --build --preset build-gainknob-vs` passes after the fix
- Runtime host re-check is still recommended after reinstalling the updated VST3

## Prevention
- For utility plugins, define the neutral preset first, then derive gain/pan/filter math from that requirement
- If `GAIN=0`, `PAN=0`, and filter is bypassed, `processBlock()` should leave the signal unchanged
- Treat any default attenuation as a DSP bug unless the product is explicitly designed around a non-unity pan law

## Related Patterns
- See also: `troubleshooting/patterns/juce8-critical-patterns.md`
