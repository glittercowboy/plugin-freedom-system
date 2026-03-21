# FAT - Creative Brief

## Vision
FAT is a MIDI-triggered sample shaping instrument for sub bass and low-end sounds. The user loads any WAV file and FAT gives them a focused set of controls to sculpt it into a tight, powerful sub — with control over dynamics, stereo width, harmonic saturation, and a tasteful low-end boost.

## Core Concept
"Load your sub, make it FAT." A simple, purposeful instrument: no synthesis, no complex routing — just a WAV loader and five essential knobs that do exactly what producers need for low-end design.

## Playback Model
- **MIDI-triggered instrument** (VST3/AU)
- Note-on starts sample playback from beginning, applies attack envelope
- Note-off triggers release envelope
- One voice (monophonic) — sub bass doesn't need polyphony

## Parameters

### Attack
- Controls the amplitude envelope attack time
- Range: near-instant to ~500ms
- Shapes how the sub hits — snappy vs. swell

### Release
- Controls the amplitude envelope release time
- Range: near-instant to ~2000ms
- Shapes the tail — tight or sustaining

### Width
- Center (12 o'clock): original sample (mono or stereo as loaded)
- Left (fully CCW): narrows to mono
- Right (fully CW): heavy stereo widening
- Implementation: mid-side processing or Haas effect / stereo spread

### Distortion
- Range: light to heavy
- Character: harmonic saturation — adds warmth and presence without sounding harsh
- Type TBD (soft clip, tube-style, or bitcrush light)

### Sub EQ Boost
- A tasteful fixed-shape low shelf or bell boost in the sub frequencies (~40-80 Hz)
- Range: subtle to moderate boost
- Adds body and weight without being heavy-handed

## WAV Loader
- User loads any WAV file via file browser (drag & drop or button)
- File path persisted between sessions (APVTS or plugin state)
- Supports mono and stereo WAV files
- Sample plays back at original pitch (no pitch shifting in v1)

## UI Direction
- Start with WebView mockup image (post-brief)
- User has React design code as reference/inspiration
- Aesthetic: dark, heavy, purposeful — matches the "FAT" name
- 5 knobs as primary controls + WAV load button

## Format
- VST3 + AU (Instrument)
- Monophonic
- No MIDI output

## Target Use Case
Producer has a signature sub bass sample (kick sub, 808, custom sine bounce) and wants a dedicated plugin to shape it per session — tighter attack for a punchy track, wider for a big room feel, a touch of saturation for analog warmth.
