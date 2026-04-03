# HarmInt — Parameter Specification (Draft)

**Status:** Draft (auto-generated from creative brief for Stage 0 planning)
**Note:** Full parameter-spec.md required before Stage 1 implementation.

---

## Parameter Table

| ID | Name | Type | Range | Default | Unit | Description |
|---|---|---|---|---|---|---|
| ROOT_NOTE | Root Note | Choice | 0–11 (C, C#, D, D#, E, F, F#, G, G#, A, A#, B) | 0 (C) | — | Tonic of the active scale |
| SCALE_TYPE | Scale | Choice | 0–12 (see Scale List) | 0 (Major) | — | Active musical scale |
| INTERVAL | Interval | Choice | 0–3 (3rd, 5th, 6th, Octave) | 0 (3rd) | — | Diatonic interval for harmony voice |
| MIX | Mix | Float | 0.0–1.0 | 0.5 | — | Dry/wet blend (0 = dry only, 1 = wet only) |
| HARMONY_LEVEL | Harmony Level | Float | 0.0–1.0 | 0.8 | — | Output level of harmony voice only |
| MIDI_LEARN | MIDI Learn | Bool | off/on | off | — | Enables MIDI note-to-root-note override |

---

## Scale List (SCALE_TYPE choices)

| Index | Name | Notes |
|---|---|---|
| 0 | Major (Ionian) | W W H W W W H |
| 1 | Dorian | W H W W W H W |
| 2 | Phrygian | H W W W H W W |
| 3 | Lydian | W W W H W W H |
| 4 | Mixolydian | W W H W W H W |
| 5 | Natural Minor (Aeolian) | W H W W H W W |
| 6 | Locrian | H W W H W W W |
| 7 | Harmonic Minor | W H W W H WH H |
| 8 | Melodic Minor (ascending) | W H W W W W H |
| 9 | Major Pentatonic | W W WH W WH |
| 10 | Minor Pentatonic | WH W W WH W |
| 11 | Blues | WH W H H WH W |
| 12 | Chromatic | All 12 semitones (bypass scale snapping) |

---

## Interval Semantics

All intervals are **diatonic** (scale-aware), not fixed chromatic semitone counts:

| Index | Name | Behavior |
|---|---|---|
| 0 | 3rd | +2 scale degrees above input note |
| 1 | 5th | +4 scale degrees above input note |
| 2 | 6th | +5 scale degrees above input note |
| 3 | Octave | +7 scale degrees (or fixed +12 semitones) |

When INTERVAL = Octave: always adds exactly 12 semitones (scale doesn't change octave behavior).

---

## MIDI Override

- **Trigger:** Any MIDI note-on message (channel-agnostic)
- **Effect:** Sets ROOT_NOTE to the incoming note's pitch class (note % 12)
- **SCALE_TYPE:** Unchanged (only root shifts)
- **Priority:** MIDI input overrides UI selector while MIDI_LEARN = on
- **Last value wins:** UI selector can override MIDI when MIDI_LEARN = off

---

## APVTS Parameter IDs (proposed)

```cpp
"ROOT_NOTE"      // int, 0-11
"SCALE_TYPE"     // int, 0-12
"INTERVAL"       // int, 0-3
"MIX"            // float, 0.0-1.0
"HARMONY_LEVEL"  // float, 0.0-1.0
"MIDI_LEARN"     // bool
```
