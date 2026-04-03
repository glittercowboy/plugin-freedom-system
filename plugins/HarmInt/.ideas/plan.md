# HarmInt - Implementation Plan

**Date:** 2026-04-03
**Complexity Score:** 5.0 (Complex — capped)
**Strategy:** Phase-based implementation

---

## Complexity Factors

- **Parameters:** 6 parameters (6/5 = 1.2, capped at 2.0) = **1.2**
- **Algorithms:** 5 DSP components = **5**
  - YIN Pitch Detector (custom algorithm)
  - Scale + Interval Engine (custom algorithm)
  - Phase Vocoder Pitch Shifter (custom STFT using juce::dsp::FFT)
  - Harmony Level Gain (juce::dsp::Gain)
  - Dry/Wet Mixer (juce::dsp::DryWetMixer)
- **Features:** 2 complexity features = **2**
  - FFT/frequency domain processing (+1) — Phase Vocoder uses STFT
  - External MIDI control (+1) — MIDI root note override
- **Total:** 1.2 + 5 + 2 = 8.2 → **capped at 5.0**

---

## Required CMakeLists.txt Changes

Before any implementation, these CMakeLists.txt changes are **hard prerequisites**:

```cmake
# 1. Enable MIDI input (currently FALSE — MUST change)
juce_add_plugin(HarmInt
    ...
    NEEDS_MIDI_INPUT TRUE    # ← WAS: FALSE
    ...
)

# 2. Add juce_dsp module (currently missing — MUST add)
target_link_libraries(HarmInt
    PRIVATE
        juce::juce_dsp           # ← ADD (required for FFT, DryWetMixer, Gain)
        juce::juce_audio_basics
        juce::juce_audio_devices
        juce::juce_audio_formats
        juce::juce_audio_plugin_client
        juce::juce_audio_processors
        juce::juce_audio_utils
        juce::juce_core
        juce::juce_data_structures
        juce::juce_events
        juce::juce_graphics
        juce::juce_gui_basics
    PUBLIC
        juce::juce_recommended_config_flags
        juce::juce_recommended_lto_flags
        juce::juce_recommended_warning_flags
)
```

Also required in PluginProcessor.cpp:
```cpp
bool HarmIntAudioProcessor::acceptsMidi() const override { return true; }   // ← WAS: false
```

---

## Stages

- Stage 0: Research & Planning ✓ (this document)
- Stage 1: Foundation — CMakeLists.txt fixes + project structure ← **Next**
- Stage 1: Shell — APVTS parameters (6 parameters)
- Stage 2: DSP — 3 phases (see below)
- Stage 3: GUI — 2 phases (see below)
- Stage 3: Validation — presets, pluginval, changelog

---

## Stage 2: DSP Phases

### Phase 3.1: Foundation, Parameters, MIDI + Signal Passthrough

**Goal:** Fix CMakeLists.txt, implement APVTS with all 6 parameters, MIDI override system, and verify audio passes through end-to-end with dry/wet blend working.

**Components:**
- CMakeLists.txt: Add `juce_dsp`, set `NEEDS_MIDI_INPUT TRUE`
- PluginProcessor.h: Add APVTS member, DSP member declarations
- PluginProcessor.cpp: APVTS layout with all 6 parameters, `acceptsMidi() = true`
- `prepareToPlay()`: Initialize `juce::dsp::DryWetMixer` and `juce::dsp::Gain<float>`
- `processBlock()`: MIDI override logic (ROOT_NOTE from note-on), DryWetMixer passthrough
- `getLatencySamples()`: Return 1536 (phase vocoder latency placeholder)
- `getStateInformation()` / `setStateInformation()`: APVTS XML persistence

**Test Criteria:**
- [ ] Plugin compiles and loads in DAW/Standalone without crashes
- [ ] All 6 parameters appear in DAW automation lane
- [ ] Audio passes through (dry signal audible, no silence)
- [ ] MIX knob blends between dry and silence (harmony voice not yet implemented)
- [ ] MIDI note-on events update ROOT_NOTE parameter (visible in DAW)
- [ ] MIDI_LEARN toggle enables/disables MIDI override
- [ ] State saves/restores correctly (save project, reload, parameters preserved)
- [ ] `juce_dsp` compiles without errors (validates CMakeLists.txt fix)

---

### Phase 3.2: YIN Pitch Detector + Scale & Interval Engine

**Goal:** Implement the pitch detection and scale/interval math. Output correct pitch shift ratios. No audio pitch shifting yet — validate with debug output or parameter display.

**Algorithm choice — YIN (validated by Meier et al. 2023):**
Meier et al. ["Evaluating Real-Time Pitch Estimation Algorithms", 2023] evaluated YIN and SWIPE for real-time monophonic pitch estimation at 44100 Hz, 512-sample frames:
- **YIN-On RPA = 0.926** (50-cent tolerance) — direct offline→online transfer with no accuracy penalty
- **SWIPE-On-C RPA = 0.938** — marginally better but requires multiple STFTs per frame
- Confidence threshold **0.10** validated for Voicing Recall = 0.979, VFA = 0.017
- YIN chosen: simpler implementation, time-domain only, lower CPU, equivalent accuracy for guitar
- **SWIPE-On-C documented as upgrade path** if pitch accuracy needs improvement (see Known Challenges)
- **pYIN** [Mauch & Dixon, ICASSP 2014] noted as future v2 enhancement (probabilistic threshold distributions)
- **CREPE** [Kim et al. 2018] neural pitch estimator — v3 upgrade path (ONNX-exportable, GPU-optional)
- **MAE-AST** [Mochurad 2025 / Baade et al. 2022] — NOT suitable for per-sample real-time pitch detection (37s batch latency), but identified as backend for future **auto-detect scale** feature (v3+): run asynchronously on 1s audio window to classify key/scale

**Components:**
- `YinPitchDetector` class (custom implementation in `Source/YinPitchDetector.h/.cpp`):
  - Circular ring buffer (4096 float samples)
  - `process(const float* samples, int numSamples)` — push samples, run analysis at each hop
  - Returns `PitchResult { float frequency; int midiNote; bool isVoiced; }`
  - Analysis window: 2048 samples, hop: **512 samples** (44100 Hz industry standard per Meier 2023)
  - Confidence threshold: **0.10** (paper-validated: best VR=0.979, VFA=0.017)
  - Parabolic interpolation for sub-sample accuracy
- `ScaleIntervalEngine` class (custom implementation in `Source/ScaleIntervalEngine.h/.cpp`):
  - Static compile-time scale lookup tables (13 scales)
  - `float computePitchShiftRatio(int detectedMidiNote, int rootNote, int scaleType, int interval)`
  - Chromatic bypass when `scaleType == 12`
  - All interval mappings (3rd=+2deg, 5th=+4deg, 6th=+5deg, Octave=+7deg)
- PluginProcessor integration:
  - Instantiate `YinPitchDetector` and `ScaleIntervalEngine` members
  - In `processBlock()`: feed audio to YIN, get pitch result, feed to scale engine, store `pitchShiftRatio`

**Test Criteria:**
- [ ] YIN correctly detects E2 (82.4Hz) on sustained guitar note
- [ ] YIN correctly detects E4 (330Hz) on clean guitar tone
- [ ] `isVoiced = false` returned during silence / noise (confidence < 0.10)
- [ ] Voicing detection: no false positives during 1-second silence (VFA target < 0.02)
- [ ] Scale engine returns correct shift ratio for C Major, 3rd: input C4 → output E4 (ratio ≈ 1.259)
- [ ] Scale engine returns correct shift ratio for A Minor, 5th: input A4 → output E5 (ratio ≈ 1.5)
- [ ] Chromatic bypass: SCALE_TYPE=12, INTERVAL=3rd (+4 semitones) → ratio = 2^(4/12) ≈ 1.260
- [ ] Octave interval: always returns ratio = 2.0 regardless of scale
- [ ] ROOT_NOTE parameter change updates scale calculation on next hop
- [ ] No crashes on sustained input, repeated parameter changes

---

### Phase 3.3: Phase Vocoder Pitch Shifter + Full Integration

**Goal:** Implement the STFT phase vocoder for pitch shifting and wire the complete signal chain: YIN → Scale Engine → Phase Vocoder → Gain → DryWetMixer.

**Components:**
- `PhaseVocoder` class (custom implementation in `Source/PhaseVocoder.h/.cpp`):
  - `juce::dsp::FFT fft { 11 }` — 2048-point FFT
  - `prepare(double sampleRate, int maxBlockSize)` method
  - `setPitchRatio(float ratio)` method — called from processBlock
  - `process(const float* inputSamples, float* outputSamples, int numSamples)` method
  - Analysis ring buffer, synthesis overlap-add buffer
  - Hann window precomputed at prepare() time
  - Phase accumulation for synthesis (lastPhase, sumPhase arrays)
- PluginProcessor integration:
  - `prepareToPlay()`: Call `pitchVocoder.prepare(sampleRate, samplesPerBlock)`
  - `releaseResources()`: Reset vocoder state
  - `processBlock()` full chain:
    1. `dryWetMixer.pushDrySamples(block)` — capture dry
    2. MIDI root override
    3. `yinDetector.process(...)` — detect pitch
    4. `scaleEngine.computePitchShiftRatio(...)` — compute ratio
    5. `phaseVocoder.setPitchRatio(ratio)`
    6. `phaseVocoder.process(...)` — pitch shift
    7. `harmonyGain.process(block)` — HARMONY_LEVEL
    8. `dryWetMixer.mixWetSamples(block)` — MIX blend

**Test Criteria:**
- [ ] Harmony voice is audible at default settings (MIX=0.5, HARMONY_LEVEL=0.8)
- [ ] Playing C on guitar produces E harmony (C Major, 3rd interval)
- [ ] Changing INTERVAL changes harmony interval in real time
- [ ] Changing ROOT_NOTE shifts harmony key in real time
- [ ] Changing SCALE_TYPE changes which notes the harmony snaps to
- [ ] MIX = 0.0 → only dry guitar audible
- [ ] MIX = 1.0 → only harmony voice audible
- [ ] HARMONY_LEVEL = 0.0 → silence when MIX = 1.0
- [ ] No clicks or pops on parameter changes
- [ ] No audio artifacts during silent input sections
- [ ] Latency reported correctly via `getLatencySamples()` (1536 samples)
- [ ] CPU usage acceptable (< 20% single core at 48kHz/512 buffer)

---

## Stage 3: GUI Phases

### Phase 4.1: Layout and Basic Controls

**Goal:** Implement a clean, minimalist WebView-based UI with all controls visible and styled. No parameter binding yet — static layout only.

**Components:**
- Copy v1-ui.html to `Source/ui/public/index.html` (WebView-based UI)
- Configure CMakeLists.txt for binary resources:
  ```cmake
  juce_add_binary_data(HarmInt_UIResources
      SOURCES
          Source/ui/public/index.html
          Source/ui/public/js/juce/index.js
          Source/ui/public/js/juce/check_native_interop.js
  )
  target_link_libraries(HarmInt PRIVATE HarmInt_UIResources)
  ```
- Add `NEEDS_WEB_BROWSER TRUE` to `juce_add_plugin()` if using WebView UI
- PluginEditor.h: WebBrowserComponent + relay declarations
- PluginEditor.cpp: WebView setup, resource provider, window size

**UI Layout (from creative brief):**
```
┌─────────────────────────────────────────┐
│  HarmInt                                │
│                                         │
│  ROOT    SCALE                          │
│  [C▾]   [Major Pentatonic         ▾]   │
│                                         │
│  INTERVAL       MIX        LEVEL        │
│  [3rd ▾]       [──●──]    [──●──]      │
│                                         │
│  MIDI LEARN  [●]                        │
└─────────────────────────────────────────┘
```

**Critical patterns (from juce8-critical-patterns.md):**
- Use `std::unique_ptr` for all relay and attachment members (Pattern #11)
- Initialization order: Relays → WebView → Attachments (Pattern #11)
- Add `check_native_interop.js` to binary resources (Pattern #13)
- `NEEDS_WEB_BROWSER TRUE` in juce_add_plugin (Pattern #9)

**Test Criteria:**
- [ ] WebView window opens at correct plugin size
- [ ] Plugin title "HarmInt" visible
- [ ] ROOT dropdown shows note names (C, C#, D... B)
- [ ] SCALE dropdown shows all 13 scale names
- [ ] INTERVAL dropdown shows: 3rd, 5th, 6th, Octave
- [ ] MIX knob visible with label
- [ ] LEVEL knob visible with label
- [ ] MIDI LEARN toggle visible
- [ ] Dark background, minimalist typography matches aesthetic

---

### Phase 4.2: Parameter Binding and Interaction

**Goal:** Two-way parameter communication — UI controls update DSP, host automation updates UI.

**Components:**
- JavaScript relay connections for all 6 parameters
- APVTS ↔ WebView relay for: ROOT_NOTE, SCALE_TYPE, INTERVAL, MIX, HARMONY_LEVEL, MIDI_LEARN
- Event format (from juce8-critical-patterns.md Pattern #7):
  - JS → C++: `{ type: "parameter_change", id: "ROOT_NOTE", value: 0.5 }`
  - C++ → JS: `{ type: "parameter_update", id: "ROOT_NOTE", value: 0.5 }`
- `valueChangedEvent` callbacks — no parameters passed (Pattern #15):
  ```javascript
  rootNoteState.valueChangedEvent.addListener(() => {
      const value = rootNoteState.getNormalisedValue();  // Read, don't receive
      updateRootNoteDisplay(value);
  });
  ```
- Knob drag interaction — relative drag pattern (Pattern #16)
- `WebSliderParameterAttachment` with 3rd parameter `nullptr` (Pattern #12)

**Test Criteria:**
- [ ] ROOT dropdown selection changes DSP root note in real time
- [ ] SCALE dropdown selection changes active scale in real time
- [ ] INTERVAL dropdown changes harmony interval audibly
- [ ] MIX knob drag updates dry/wet blend
- [ ] LEVEL knob drag updates harmony voice volume
- [ ] MIDI LEARN toggle enables/disables MIDI root override
- [ ] Host automation of ROOT_NOTE updates dropdown display
- [ ] Host automation of MIX updates knob position
- [ ] Preset save/load restores all UI control positions
- [ ] ROOT_NOTE updates from MIDI note-on reflected in UI dropdown
- [ ] No frozen knobs or broken parameter binding

---

## Implementation Notes

### Thread Safety

- All parameter reads use `getRawParameterValue()->load()` (atomic, audio-thread safe)
- MIDI root override uses `setValueNotifyingHost()` from audio thread (safe in JUCE)
- Phase vocoder state (lastPhase, sumPhase) is private to audio thread — no sharing needed
- UI reads parameter values via APVTS `valueChangedEvent` — message thread only
- No shared mutable state between audio and message threads

### Performance

- YIN pitch detector: ~5–8% CPU @ 48kHz (2048-window, 512-hop)
- Phase vocoder: ~3–5% CPU @ 48kHz (4 FFTs per hop, N=2048)
- Harmony Level Gain + DryWetMixer: ~0.5% CPU
- **Total estimated:** 8–14% single core @ 48kHz / 512-sample buffer
- All buffers pre-allocated in `prepareToPlay()` — zero heap allocation in `processBlock()`

### Latency

- Phase vocoder analysis latency: N/2 = 1024 samples
- Plus hop delay: 512 samples
- **Total: 1536 samples** (~32ms @ 48kHz, ~34.8ms @ 44.1kHz)
- Report via `getLatencySamples()` returning 1536
- DAW compensates automatically by delaying other tracks
- Acceptable per creative brief ("quality-first, latency secondary")

### Denormal Protection

- `juce::ScopedNoDenormals noDenormals;` at start of `processBlock()` (already in shell)
- Phase vocoder `sumPhase` accumulator: flush values below `1e-10f` periodically
- YIN difference function: add small epsilon before division to avoid zero denominators

### Known Challenges

1. **Phase vocoder "phasiness" artifacts on fast playing:**
   - Mitigation: 75% overlap (4× overlap factor), Hann analysis+synthesis window
   - If artifacts are severe: implement transient detection → phase reset at transients
   - Fallback: RubberBand library integration (documented in architecture.md Risk 1)
   - Note: IoT VLSI paper (IJRASET 2024) notes wavelet transforms handle transient-heavy signals better — wavelet-based pitch shift is a v2 option

2. **YIN pitch accuracy — upgrade paths if accuracy insufficient:**
   - Current: YIN-On RPA 0.926 @ 50 cents tolerance (Meier et al. 2023)
   - **SWIPE-On-C** (RPA 0.938): requires multiple STFTs per frame — implement if YIN produces audible wrong-note harmonies
   - **pYIN** [Mauch & Dixon, ICASSP 2014]: probabilistic threshold distributions, more robust on noisy guitar input (bends, string noise) — prioritized for v2.0

3. **Pitch detection on guitar with bends/vibrato:**
   - YIN may "chase" pitch during bends → harmony follows continuously (musical behavior)
   - Smoothing via `juce::LinearSmoothedValue<float>` on pitchShiftRatio (10-20ms ramp)
   - Prevents clicks when pitch jumps rapidly between notes

4. **Scale quantization at chromatic notes:**
   - Notes between scale degrees → snap to nearest degree
   - May cause unexpected harmony on chromatic runs (by design — stays diatonic)
   - Document this behavior in plugin description

5. **MIDI root override while playing:**
   - ROOT_NOTE change mid-note changes the target pitch mid-phrase
   - Phase vocoder ratio change mid-frame → potential click
   - Mitigation: apply `juce::LinearSmoothedValue<float>` on pitchShiftRatio (20ms ramp)

6. **juce::dsp::FFT order requirement:**
   - `fft.prepare(11)` MUST be called before any FFT operations
   - Order is log2(N): for N=2048, order=11
   - Failing to call `prepare()` causes undefined behavior / crashes

7. **juce_dsp not linked (CRITICAL — must fix in Stage 1):**
   - Current CMakeLists.txt missing `juce::juce_dsp`
   - All DSP classes will fail to compile until this is added
   - First task in Stage 1 implementation

---

## References

- Creative brief: `plugins/HarmInt/.ideas/creative-brief.md`
- Parameter spec (draft): `plugins/HarmInt/.ideas/parameter-spec-draft.md`
- DSP architecture: `plugins/HarmInt/.ideas/architecture.md`
- Critical JUCE 8 patterns: `troubleshooting/patterns/juce8-critical-patterns.md`

**Algorithm references:**
- de Cheveigné & Kawahara (2002) — YIN: A fundamental frequency estimator for speech and music. JASA 111(4), pp. 1917–1930
- Meier, Schwär, Krump, Müller (2023) — "Evaluating Real-Time Pitch Estimation Algorithms for Creative Music Game Interaction." 4th Workshop InfDH, LNI, GI Bonn. *(Validates YIN-On accuracy 0.926 RPA, confidence threshold 0.10, frame size 512 @ 44100Hz)*
- Mauch & Dixon (2014) — pYIN: A Fundamental Frequency Estimator Using Probabilistic Threshold Distributions. ICASSP. *(v2.0 upgrade path)*
- Camacho & Harris (2008) — SWIPE: A sawtooth waveform inspired pitch estimator. JASA 124(3), pp. 1638–1652. *(SWIPE-On-C: alternative if YIN insufficient)*
- Laroche & Dolson (1999) — Phase vocoder pitch shifting paper
- Zölzer (2011) — DAFX textbook, Chapter 7 (STFT processing)
- Kumar et al. (2024) — "Advanced Signal Processing Algorithms for IoT Devices." IJRASET Vol. 12 Issue XI. *(Validates STFT tradeoffs for real-time audio)*
- Mochurad (2025) — "Comparative Analysis of Audio-MAE and MAE-AST Models for Real-Time Audio Classification." Automatika 66(3), pp. 503–514. *(Confirms Mel spectrogram/STFT as dominant real-time audio representation; MAE-AST as future v3 auto-detect scale backend)*

**Reference implementations (for DSP phase):**
- GainKnob — WebView parameter binding pattern
- TapeAge — juce_dsp ProcessSpec/prepare() pattern
- DriveVerb — juce::dsp::DryWetMixer usage pattern
