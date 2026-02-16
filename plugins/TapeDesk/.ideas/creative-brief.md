# TapeDesk - Creative Brief

## Overview

**Type:** Utility / Instrument (Standalone + VST)
**Core Concept:** A 4-track cassette recorder modeled after the TEAC Tascam Model 144 — the simplest DAW ever, built for capturing ideas with tape warmth
**Status:** 💡 Ideated
**Created:** 2026-02-15

## Vision

TapeDesk is a faithful recreation of the 4-track cassette recording experience, specifically modeled on the iconic TEAC Tascam Model 144 Portastudio. The goal is radical simplicity: open it, press record, capture your idea. No project management overhead, no endless routing — just the warm, slightly imperfect sound of tape and the immediacy of a 4-track workflow.

The plugin runs as a full standalone application (the primary use case) and can also be loaded as a self-contained VST in a DAW, managing its own audio entirely independent of the DAW timeline. Sessions save to disk and persist between opens, just like a real tape machine with a cassette you can come back to later.

The aesthetic is skeuomorphic: it looks and behaves like the actual Tascam 144 hardware — brown/tan panels, glowing VU meters, physical-feeling transport controls, track faders.

## Parameters

### Transport
| Parameter | Range | Default | Description |
|-----------|-------|---------|-------------|
| Play | Button | Off | Start playback |
| Stop | Button | - | Stop transport |
| Record | Button | Off | Arm + record on armed tracks |
| Rewind | Button | - | Rewind to start or hold to scrub |
| FastForward | Button | - | Fast forward, hold to scrub |
| TapePosition | 0–max samples | 0 | Current position in the session |

### Per Track (×4)
| Parameter | Range | Default | Description |
|-----------|-------|---------|-------------|
| TrackN_Level | 0–1 | 0.8 | Input/playback volume fader |
| TrackN_RecArm | Bool | Off | Arm track for recording |
| TrackN_InputSrc | Choice | Mic/Line | Input source selector |
| TrackN_EQ_Bass | -6 to +6 dB | 0 | Low shelf EQ (≈100 Hz) |
| TrackN_EQ_Treble | -6 to +6 dB | 0 | High shelf EQ (≈10 kHz) |

### Master Section
| Parameter | Range | Default | Description |
|-----------|-------|---------|-------------|
| MasterLevel | 0–1 | 0.8 | Master output level |
| MasterVU_L | Display | - | Left VU meter output level |
| MasterVU_R | Display | - | Right VU meter output level |

### Tape Character
| Parameter | Range | Default | Description |
|-----------|-------|---------|-------------|
| TapeSaturation | 0–1 | 0.3 | Soft-clip saturation warmth amount |
| WowAmount | 0–1 | 0.2 | Slow pitch drift (wow) depth |
| FlutterAmount | 0–1 | 0.1 | Fast pitch modulation (flutter) depth |

### Onboard FX (Tascam 144 authentic)
| Parameter | Range | Default | Description |
|-----------|-------|---------|-------------|
| ReverbSend | 0–1 | 0 | Send level to onboard spring reverb |
| ReverbDecay | 0.3–4.0 s | 1.5 | Reverb tail length |
| EchoSend | 0–1 | 0 | Send level to echo/tape delay |
| EchoTime | 50–600 ms | 250 | Echo delay time |
| EchoFeedback | 0–0.8 | 0.3 | Echo feedback/repeat level |

## UI Concept

**Layout:** Faithful skeuomorphic recreation of the TEAC Tascam Model 144
**Visual Style:** Warm brown/tan brushed metal panels, dark transport section, analog VU meters with needle animation, plastic-feel knobs and faders
**Key Elements:**
- 4 channel strips (left side) with input level faders, rec-arm buttons, EQ knobs
- Physical tape transport bar (center bottom): PLAY / STOP / REC / REW / FF with metal-look buttons
- Dual VU needle meters (right side) — animated with ballistic physics (fast attack, slow decay)
- FX send section: reverb spring diagram, echo tap controls
- Tape counter display (7-segment LED style showing position in minutes:seconds)
- Skeuomorphic cassette window showing tape movement when playing/recording

## Use Cases

- Capturing song sketches in real-time without DAW complexity
- Layering acoustic instrument recordings (guitar + vocals + bass + keys)
- Creating lo-fi / vintage recordings with authentic cassette character
- Using as a standalone sketchpad that sessions persist between opens
- Loading as a VST to use its recordings as a playback source in a mix

## Inspirations

- **TEAC Tascam Model 144 Portastudio** — the direct hardware model
- **Teenage Engineering OP-1** — radical interface simplicity for a complex instrument
- **Audiothing Reels** — software tape machine plugin with authentic character
- **Portastudio iOS app** — digital Portastudio recreation for reference

## Technical Notes

- **Plugin type:** IS_SYNTH (audio generator — plays back recorded audio without input bus in DAW mode)
- **Tape saturation:** Soft-clip waveshaper (tanh or polynomial) applied to playback/input
- **Wow:** LFO at 0.5–2 Hz modulating playback sample read position (linear interpolation)
- **Flutter:** LFO at 4–12 Hz (higher frequency), lower amplitude than wow
- **Spring reverb:** Schroeder reverb network or juce::dsp::Reverb with short pre-delay
- **Echo:** Single tap delay line with feedback, optional LPF on feedback path
- **Session persistence:** Audio stored as WAV files in a session folder, loaded on open
- **VU meters:** requestAnimationFrame animation loop with ballistic physics (attack 0.4, decay 0.15)
- **CRITICAL COMPLEXITY:** Real-time audio recording to disk is significantly more complex than typical JUCE plugins — requires background thread disk I/O, ring buffers, and careful thread safety. This is the primary technical risk.

## Next Steps

- [ ] Create UI mockup (`/dream TapeDesk` → option 3)
- [ ] Start implementation (`/plan TapeDesk` then `/implement TapeDesk`)
