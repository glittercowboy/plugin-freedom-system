# CUT - Parameter Specification

## User-Facing Parameters

| ID | Name | Type | Min | Max | Default | Unit | Taper |
|----|------|------|-----|-----|---------|------|-------|
| CUT | CUT | Float | 0.0 | 1.0 | 0.5 | — | Linear |

## Internal (Fixed) DSP Parameters

These are not exposed to the user. They are hardcoded constants in the DSP.

### Overdrive Stage
| Parameter | Value |
|-----------|-------|
| Drive | 0 dB |
| Output | -1.0 dB (≈ 0.8913 linear) |
| Tone | 20,000 Hz (high-shelf / tone filter) |

### Expander Stage
| Parameter | Value |
|-----------|-------|
| Threshold | -50.0 dB |
| Ratio | 0.80:1 (downward expansion) |
| Gain (makeup) | -10.0 dB (≈ 0.3162 linear) |
| Output Clip | SOFT |
| Knee | 1.0 (dB width) |
| Attack | 0.0 ms |
| Release | 98.0 ms |
| Mode | Peak detection |

## APVTS Layout

```cpp
AudioProcessorValueTreeState::ParameterLayout createParameterLayout()
{
    std::vector<std::unique_ptr<RangedAudioParameter>> params;

    params.push_back(std::make_unique<AudioParameterFloat>(
        "CUT",          // parameterID
        "CUT",          // name
        NormalisableRange<float>(0.0f, 1.0f, 0.01f),
        0.5f            // default
    ));

    return { params.begin(), params.end() };
}
```

## Notes

- CUT at 0.0 = 100% dry signal (bypass)
- CUT at 1.0 = 100% processed signal (full Overdrive + Expander chain)
- Intermediate values are a linear dry/wet crossfade
- No automation of internal DSP parameters — they are compile-time constants
