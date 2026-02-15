# NineONine - Creative Brief

## Concept

A synthesized TR-909 drum instrument plugin with a Daft Punk / French House aesthetic. Not a sequencer - a playable drum rack instrument where each voice is mapped to MIDI notes (GM drum map), designed for use with a DAW piano roll. Full 909 kit via DSP synthesis with a single swappable FX module at the master bus.

## Aesthetic / Vibe

- Daft Punk / French House - mechanical, filtered, punchy
- Modded 909 character - not pristine, has grit and personality
- Hardware feel - knobs that feel tactile, analog-ish UI
- Dark, industrial look (think robot rock, harder better faster stronger)

## Sound Engine

**Source:** Fully synthesized 909 sounds via DSP (no sample playback)
- Classic analog modeling per voice type (kick uses sine + exponential decay, snare uses noise + tone, etc.)
- All voices tuned to behave like a real 909

**Full Kit - 11 voices (GM drum map):**
| Voice       | GM Note | Description |
|-------------|---------|-------------|
| Kick        | C1 (36) | Deep sine sweep + click transient |
| Snare       | D1 (38) | Noise + tone blend |
| Low Tom     | A0 (45) | 909-style tom |
| Mid Tom     | B0 (47) | 909-style tom |
| Hi Tom      | C#1 (50)| 909-style tom |
| Closed Hat  | F#1 (42)| Metallic noise burst |
| Open Hat    | A#1 (46)| Metallic noise with longer decay |
| Ride        | D#2 (51)| Ride cymbal character |
| Crash       | C#2 (49)| Cymbal crash |
| Rim Shot    | C#1 (37)| Rimshot crack |
| Clap        | D#1 (39)| Layered noise clap |

**Per-Voice Controls (classic 909 style):**
- Tune (pitch offset)
- Attack
- Decay
- Level
- Pan

## FX Module (Global Master Bus)

One FX slot that can be switched between 4 modes. Only one active at a time.

### FX Modes:
1. **8-Bit** - Bit crusher + sample rate reducer for lo-fi crunch
2. **Tube Drive** - Warm analog tube saturation/overdrive
3. **JUNO Chorus** - Classic BBD-style chorus (Roland JUNO-106 character)
4. **Slap Delay** - Short slapback delay (rockabilly/room echo vibe, ~50-150ms)

Each FX mode has its own small parameter set (2-4 knobs relevant to that effect).

## MIDI Layout

Standard General MIDI drum map - compatible with any DAW's drum editor view. Drums trigger on their standard GM note numbers.

## Plugin Format

- VST3 + AU (macOS)
- Instrument plugin (not effect)
- Polyphonic (multiple simultaneous drum hits)
- MIDI input → synthesized audio output
- No internal sequencer

## Reference Plugins / Inspiration

- Roland TR-909 (hardware)
- Ableton Drum Rack (workflow)
- LinnDrum / MPC drum instruments (playability)
- D16 Nepheton (synthesized 909 accuracy)

## What This Is NOT

- Not a step sequencer
- Not a sample player (fully synthesized)
- Not trying to be a full DAW inside a DAW

## Success Criteria

1. Sounds convincingly 909-like from pure synthesis
2. Each FX mode has clear, usable character
3. Works intuitively with a DAW piano roll
4. Has the Daft Punk grit - not clean, not pristine
