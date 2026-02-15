# NineONine - Parameter Specification (Draft)

## Global Parameters

| Parameter   | Type   | Range      | Default | Description                        |
|-------------|--------|------------|---------|------------------------------------|
| MasterLevel | Float  | 0.0 - 1.0  | 0.8     | Master output volume               |
| FXMode      | Int    | 0 - 3      | 0       | Active FX (0=8bit, 1=Tube, 2=JUNO, 3=Slap) |
| FXMix       | Float  | 0.0 - 1.0  | 0.5     | Dry/wet blend for FX bus           |

---

## Per-Voice Parameters (x11 voices)

Each voice prefix: `V[N]_` where N = 0-10 (Kick, Snare, RimShot, Clap, LowTom, MidTom, HiTom, ClosedHat, OpenHat, Ride, Crash)

| Parameter   | Type  | Range       | Default | Description           |
|-------------|-------|-------------|---------|-----------------------|
| V[N]_Level  | Float | 0.0 - 1.0   | 0.75    | Voice volume          |
| V[N]_Pan    | Float | -1.0 - 1.0  | 0.0     | Stereo panning        |
| V[N]_Tune   | Float | -12.0 - 12.0| 0.0     | Pitch offset (semitones) |
| V[N]_Attack | Float | 0.001 - 0.1 | varies  | Attack time (seconds) |
| V[N]_Decay  | Float | 0.05 - 2.0  | varies  | Decay time (seconds)  |

**Voice defaults (Decay):**
- Kick: 0.5s
- Snare: 0.2s
- RimShot: 0.1s
- Clap: 0.15s
- LowTom: 0.4s
- MidTom: 0.3s
- HiTom: 0.25s
- ClosedHat: 0.05s
- OpenHat: 0.4s
- Ride: 0.8s
- Crash: 1.2s

---

## FX Module Parameters

### 8-Bit Mode
| Parameter     | Type  | Range    | Default | Description                    |
|---------------|-------|----------|---------|--------------------------------|
| FX8_BitDepth  | Int   | 4 - 16   | 8       | Bit depth reduction            |
| FX8_SRReduce  | Float | 1.0 - 16.0 | 4.0   | Sample rate divisor            |
| FX8_Drive     | Float | 0.0 - 1.0 | 0.3    | Input drive before bit crush   |

### Tube Drive Mode
| Parameter     | Type  | Range    | Default | Description                    |
|---------------|-------|----------|---------|--------------------------------|
| FXTube_Drive  | Float | 0.0 - 1.0 | 0.4   | Drive amount                   |
| FXTube_Tone   | Float | 0.0 - 1.0 | 0.5   | Tone/brightness                |
| FXTube_Bias   | Float | 0.0 - 1.0 | 0.5   | Tube bias (symmetry of clip)   |

### JUNO Chorus Mode
| Parameter      | Type  | Range      | Default | Description                  |
|----------------|-------|------------|---------|------------------------------|
| FXChorus_Rate  | Float | 0.1 - 5.0  | 0.8     | LFO rate (Hz)                |
| FXChorus_Depth | Float | 0.0 - 1.0  | 0.5     | Modulation depth             |
| FXChorus_Mode  | Int   | 0 - 1      | 0       | JUNO-I or JUNO-II character  |

### Slap Delay Mode
| Parameter      | Type  | Range       | Default | Description                 |
|----------------|-------|-------------|---------|-----------------------------|
| FXSlap_Time    | Float | 0.03 - 0.25 | 0.08    | Delay time (seconds)        |
| FXSlap_Feedback| Float | 0.0 - 0.7   | 0.2     | Feedback amount             |
| FXSlap_Tone    | Float | 0.0 - 1.0   | 0.6     | High-cut on delay tail      |

---

## MIDI Mapping

| Voice       | GM Note | MIDI # |
|-------------|---------|--------|
| Kick        | C1      | 36     |
| Snare       | D1      | 38     |
| RimShot     | C#1     | 37     |
| Clap        | D#1     | 39     |
| ClosedHat   | F#1     | 42     |
| OpenHat     | A#1     | 46     |
| LowTom      | A1      | 45     |
| MidTom      | B1      | 47     |
| HiTom       | C#2     | 50     |
| Ride        | D#2     | 51     |
| Crash       | C#2     | 49     |

## Estimated Parameter Count

- Global: 3
- Per-voice (11 × 5): 55
- FX modes (3+3+3+3): 12
- **Total: ~70 parameters**
