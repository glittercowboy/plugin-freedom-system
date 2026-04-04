# HarmInt — Parameter Specification

**Status:** Final (promoted from draft for Stage 1 implementation)
**Plugin:** HarmInt — Intelligent Guitar Harmonizer
**Format:** VST3 + Standalone (Windows)

---

## Parameter Table

| ID | Name | APVTS Type | Range | Default | Description |
|---|---|---|---|---|---|
| ROOT_NOTE | Root Note | AudioParameterChoice | 0–11 (C, C#, D, D#, E, F, F#, G, G#, A, A#, B) | 0 (C) | Tonic of the active scale |
| SCALE_TYPE | Scale | AudioParameterChoice | 0–12 (13 scales — see Scale List) | 0 (Major) | Active musical scale |
| INTERVAL | Interval | AudioParameterChoice | 0–3 (3rd, 5th, 6th, Octave) | 0 (3rd) | Diatonic interval for harmony voice |
| MIX | Mix | AudioParameterFloat | 0.0–1.0 | 0.5 | Dry/wet blend (0 = dry only, 1 = wet only) |
| HARMONY_LEVEL | Harmony Level | AudioParameterFloat | 0.0–1.0 | 0.8 | Output level of harmony voice only |
| MIDI_LEARN | MIDI Learn | AudioParameterBool | false/true | false | Enables MIDI note-to-root-note override |

---

## APVTS Layout (C++)

```cpp
juce::AudioProcessorValueTreeState::ParameterLayout createParameterLayout()
{
    juce::StringArray rootNotes  { "C","C#","D","D#","E","F","F#","G","G#","A","A#","B" };
    juce::StringArray scaleNames { "Major","Dorian","Phrygian","Lydian","Mixolydian",
                                   "Natural Minor","Locrian","Harmonic Minor",
                                   "Melodic Minor","Major Pentatonic","Minor Pentatonic",
                                   "Blues","Chromatic" };
    juce::StringArray intervals  { "3rd","5th","6th","Octave" };

    std::vector<std::unique_ptr<juce::RangedAudioParameter>> params;

    params.push_back(std::make_unique<juce::AudioParameterChoice>("ROOT_NOTE", "Root Note", rootNotes, 0));
    params.push_back(std::make_unique<juce::AudioParameterChoice>("SCALE_TYPE", "Scale",     scaleNames, 0));
    params.push_back(std::make_unique<juce::AudioParameterChoice>("INTERVAL",   "Interval",  intervals, 0));
    params.push_back(std::make_unique<juce::AudioParameterFloat> ("MIX",           "Mix",           0.0f, 1.0f, 0.5f));
    params.push_back(std::make_unique<juce::AudioParameterFloat> ("HARMONY_LEVEL", "Harmony Level", 0.0f, 1.0f, 0.8f));
    params.push_back(std::make_unique<juce::AudioParameterBool>  ("MIDI_LEARN",    "MIDI Learn",    false));

    return { params.begin(), params.end() };
}
```

---

## Scale List

| Index | Name | Interval Formula |
|---|---|---|
| 0 | Major (Ionian) | W W H W W W H |
| 1 | Dorian | W H W W W H W |
| 2 | Phrygian | H W W W H W W |
| 3 | Lydian | W W W H W W H |
| 4 | Mixolydian | W W H W W H W |
| 5 | Natural Minor (Aeolian) | W H W W H W W |
| 6 | Locrian | H W W H W W W |
| 7 | Harmonic Minor | W H W W H W+H H |
| 8 | Melodic Minor (ascending) | W H W W W W H |
| 9 | Major Pentatonic | W W W+H W W+H |
| 10 | Minor Pentatonic | W+H W W W+H W |
| 11 | Blues | W+H W H H W+H W |
| 12 | Chromatic | All 12 semitones (bypasses scale snapping) |

---

## Interval Semantics

All intervals are **diatonic** (scale-aware), not fixed chromatic semitone offsets:

| Index | Name | Behavior |
|---|---|---|
| 0 | 3rd | +2 scale degrees above detected note |
| 1 | 5th | +4 scale degrees above detected note |
| 2 | 6th | +5 scale degrees above detected note |
| 3 | Octave | Always +12 semitones (fixed, scale-independent) |

---

## MIDI Override

- **Trigger:** Any MIDI note-on message (channel-agnostic)
- **Condition:** `MIDI_LEARN == true`
- **Effect:** Sets `ROOT_NOTE` to `incomingNote % 12`
- **SCALE_TYPE:** Unchanged — only the root shifts
- **Last value wins:** When `MIDI_LEARN == false`, UI selector resumes control

---

## UI Widget Mapping

| Parameter | Widget Type | Notes |
|---|---|---|
| ROOT_NOTE | Dropdown (12 items) | MIDI input updates this in real time |
| SCALE_TYPE | Dropdown (13 items) | — |
| INTERVAL | Dropdown (4 items) | — |
| MIX | Rotary knob | 0–100% label |
| HARMONY_LEVEL | Rotary knob | 0–100% label |
| MIDI_LEARN | Toggle button | LED-style indicator |
