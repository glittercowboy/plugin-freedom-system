# FAT - Parameter Specification (Draft)

## Parameters

| ID | Name | Type | Range | Default | Description |
|----|------|------|-------|---------|-------------|
| attack | Attack | Float | 0.001 – 0.5 s | 0.01 s | Amplitude envelope attack time |
| release | Release | Float | 0.001 – 2.0 s | 0.3 s | Amplitude envelope release time |
| width | Width | Float | -1.0 – 1.0 | 0.0 | Stereo width: -1=mono, 0=original, +1=max wide |
| distortion | Distortion | Float | 0.0 – 1.0 | 0.0 | Harmonic saturation amount: 0=clean, 1=heavy |
| sub_boost | Sub Boost | Float | 0.0 – 12.0 dB | 0.0 dB | Low shelf/bell boost at ~60 Hz |

## Non-Parameter State

| ID | Type | Description |
|----|------|-------------|
| wav_path | String | Absolute path to loaded WAV file (saved in plugin state) |

## Notes
- Width at center (0.0) = original sample unchanged
- Distortion character TBD: soft clip preferred for warmth
- Sub Boost frequency center TBD: ~40-80 Hz range, fixed shape in v1
- No pitch shifting in v1
- Monophonic — single voice only
