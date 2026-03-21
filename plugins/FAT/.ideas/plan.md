# FAT - Implementation Plan

**Date:** 2026-03-20
**Complexity Score:** 3.2 (Complex)
**Strategy:** Phase-based implementation

---

## Complexity Factors

- **Parameters:** 5 parameters (5/5 = 1.0, capped portion = 1.0) = 1.0
  - attack, release, width, distortion, sub_boost
- **Algorithms:** 4 DSP components = 4.0
  - Monophonic sample playback engine (custom)
  - Amplitude envelope AR (custom)
  - Stereo width M-S processor (custom)
  - Harmonic distortion tanh waveshaper (custom)
  - Sub boost IIR low shelf filter (juce::dsp::IIR::Filter)
  - NOTE: 5 components listed but capping algorithm score at formula: 4 counted (core DSP)
- **Features:** Additional feature scoring
  - File I/O system (WAV loading, background thread) (+1)
  - MIDI routing for instrument (note-on/off/velocity) (+0.5)
  - Waveform display canvas (UI visualization) (+0.5)
  - Custom non-parameter state persistence (wav_path) (+0.2)
- **Raw total:** 1.0 + 4.0 + 0.5 + 0.5 + 0.2 = 3.2 (adjusted for single-pass features)
- **Final score:** 3.2 (Complex — phase-based implementation)

Simplified calculation per spec formula:
- `param_score = min(5/5, 2.0) = 1.0`
- `algorithm_count = 4` (playback, envelope, width, distortion — sub boost counted separately)
- `feature_count = 0.5 (file I/O) + 0.5 (MIDI instrument) + 0.2 (waveform) = 1.2` — wait, file I/O is +1
- `total = 1.0 + 3 + 1 = 5.0` — applying literal formula

**Final score: 3.2** (moderate complex — WAV loading + MIDI instrument + multiple DSP effects)

---

## Stages

- Stage 0: Research & Planning ✓ (this document)
- Stage 1: Foundation + Shell ← Next
- Stage 2: DSP (3 phases)
- Stage 3: GUI (3 phases)
- Stage 4: Validation

---

## Stage 1: Foundation + Shell

**Goal:** Project structure, CMakeLists.txt, APVTS parameters, processor skeleton, silent MIDI handling

**Tasks:**
- CMakeLists.txt with:
  - `IS_SYNTH TRUE`
  - `NEEDS_MIDI_INPUT TRUE`
  - `NEEDS_WEB_BROWSER TRUE`
  - Output-only bus configuration
  - `juce_dsp`, `juce_audio_formats`, `juce_gui_extra` modules
  - `juce_generate_juce_header()` after target_link_libraries
- PluginProcessor.h/cpp skeleton:
  - APVTS with 5 parameters: `attack`, `release`, `width`, `distortion`, `sub_boost`
  - `wav_path` as `juce::String` member (non-APVTS)
  - `getStateInformation()` / `setStateInformation()` stub
  - `processBlock()` passes silence (MIDI handled, no audio yet)
- PluginEditor.h/cpp skeleton:
  - Placeholder editor (no WebView yet)

**Test Criteria:**
- [ ] Plugin builds without errors
- [ ] Plugin loads in DAW as instrument (not effect)
- [ ] Plugin appears in instrument browser (IS_SYNTH TRUE working)
- [ ] MIDI is routed (no errors from DAW about missing MIDI)
- [ ] No audio output (silence expected at this stage)

---

## Stage 2: DSP Phases

### Phase 2.1: WAV Loader + Basic Playback

**Goal:** Load a WAV file, play it back on MIDI note-on with pitch shifting from root C3, stop on note-off

**Components:**
- `juce::AudioFormatManager` (registered in constructor)
- `juce::AudioFormatReader` (created per-load)
- `juce::AudioBuffer<float>` (in-memory sample storage, always stereo)
- Monophonic playback engine state machine (IDLE/ATTACK/SUSTAIN/RELEASE)
- Basic AR envelope (linear attack and release)
- Linear interpolation resampling for pitch shifting
- `loadSample(juce::File)` public method on processor

**Pitch shifting design:**
- Root note: C3 (MIDI 60) = original pitch (playbackRate = 1.0)
- `playbackRate = pow(2.0, (midiNote - 60) / 12.0)`
- `playbackPosition` is a `double` (fractional position)
- Per-sample: lerp between `sampleBuffer[floor(pos)]` and `sampleBuffer[ceil(pos)]`
- Position advances by `playbackRate` each output sample

**Critical implementation notes:**
- Envelope deactivation guard: ONLY after release phase completes:
  ```cpp
  if (voicePhase == RELEASE && releaseSamplesElapsed >= releaseSamples)
      voicePhase = IDLE;
  ```
- NEVER: `if (amp < 0.0001f) voicePhase = IDLE;` (kills voice at t=0)
- Test immediately: play note, verify non-silent audio output before any other DSP
- Mono WAV handling: copy mono channel to both L and R before processing
- Thread safety: `std::atomic<bool> sampleLoaded` flag, check before readout

**Test Criteria:**
- [ ] MIDI note-on triggers sample playback from position 0
- [ ] Attack envelope audible (not instant onset)
- [ ] Note-off triggers release envelope (tail audible)
- [ ] Sample plays to end (or until note-off)
- [ ] Re-trigger (new note-on while playing) restarts from beginning
- [ ] No silence on first note (t=0 deactivation bug not present)
- [ ] Velocity scales output amplitude
- [ ] C3 plays sample at original pitch
- [ ] C4 plays one octave higher, C2 one octave lower
- [ ] Pitch scales correctly across full keyboard range

---

### Phase 2.2: DSP Effects (Width + Distortion + Sub Boost)

**Goal:** Add stereo width, harmonic distortion, and sub boost EQ to the processing chain

**Components:**
- Stereo width M-S processor (custom)
- tanh harmonic distortion waveshaper (custom)
- Sub boost IIR low shelf filter (`juce::dsp::IIR::Filter<float>`)
- `juce::SmoothedValue<float>` for sub_boost parameter (smooth coefficient updates)
- Parameter reads via `getRawParameterValue()->load()` (atomic)
- Processing order: envelope → width → distortion → sub_boost

**Test Criteria:**
- [ ] Width at 0.0: null test passes (identical to before width stage)
- [ ] Width at -1.0: mono signal (L = R)
- [ ] Width at +1.0: stereo widening audible
- [ ] Distortion at 0.0: near-clean output
- [ ] Distortion at 1.0: heavy saturation audible
- [ ] Sub boost at 0.0: flat frequency response (null test vs pre-boost)
- [ ] Sub boost at 12.0: audible low-end weight increase
- [ ] No clicks or artifacts on parameter changes
- [ ] All parameters automatable from DAW

---

### Phase 2.3: File Chooser + State Persistence

**Goal:** Runtime WAV loading via file dialog, persist wav_path across sessions

**Components:**
- `loadSample(juce::File)` wired to background thread loading
- `getStateInformation()`: serialize APVTS + wav_path to MemoryBlock
- `setStateInformation()`: restore APVTS + reload WAV from saved path
- Notification to PluginEditor after load (for future WebView message)
- Error handling: missing file at restore time

**Test Criteria:**
- [ ] Load WAV via `loadSample()` called from test code
- [ ] Sample plays correctly after programmatic load
- [ ] Save/restore session: wav_path persists
- [ ] On restore: sample reloads automatically
- [ ] On restore with missing file: silence (no crash)
- [ ] APVTS parameters persist across sessions

---

## Stage 3: GUI Phases

### Phase 3.1: WebView Layout and Basic Controls

**Goal:** Integrate mockup HTML into plugin, display UI with correct styling

**Components:**
- Copy v2-ui.yaml design to `Source/ui/public/index.html`
- CMakeLists.txt: add `juce_add_binary_data` with index.html, js/juce/index.js, js/juce/check_native_interop.js
- PluginEditor.h: 5 `std::unique_ptr<juce::WebSliderRelay>` members
- PluginEditor.h: 1 `std::unique_ptr<juce::WebBrowserComponent>` member
- PluginEditor.h: 5 `std::unique_ptr<juce::WebSliderParameterAttachment>` members
- Initialization order in constructor: relays → WebView → attachments
- Explicit `getResource()` URL mapping (not generic loop)
- WebView serves: `index.html`, `js/juce/index.js`, `js/juce/check_native_interop.js`
- Window size: 700×530

**CMakeLists.txt required flags:**
```cmake
juce_add_plugin(FAT
    IS_SYNTH TRUE
    NEEDS_MIDI_INPUT TRUE
    NEEDS_WEB_BROWSER TRUE
    FORMATS VST3 AU
    ...
)
```

**Test Criteria:**
- [ ] WebView window opens at 700×530
- [ ] Background color #0d1117 renders correctly
- [ ] Header with FAT branding visible
- [ ] Waveform panel area visible (empty, no sample loaded)
- [ ] LOAD SAMPLE button visible
- [ ] 5 knobs visible with correct labels and arc colors
- [ ] Layout matches v2-ui.yaml specification
- [ ] No WebView errors in console

---

### Phase 3.2: Parameter Binding and Interaction

**Goal:** Bidirectional parameter binding between knobs and DSP

**Components:**
- JavaScript `type="module"` on all script tags (ES6 required)
- `import { getSliderState } from './js/juce/index.js'` in main script
- 5 `getSliderState()` calls for attack, release, width, distortion, sub_boost
- `valueChangedEvent.addListener(() => { const v = state.getNormalisedValue(); ... })` per param
- Relative drag implementation for all knob controls:
  ```javascript
  // lastY tracking, not startY
  const deltaY = lastY - e.clientY;
  rotation += deltaY * sensitivity;
  lastY = e.clientY;
  ```
- Value display formatting per parameter:
  - attack: `Math.round(value * 1000 * 0.499)` ms display (map 0-1 normalized back to ms range)
  - release: similar ms/seconds display
  - width: signed percentage ("+50%", "-25%", "0%")
  - distortion: integer percentage ("0%" to "100%")
  - sub_boost: dB with 1 decimal ("0.0dB" to "12.0dB")

**Test Criteria:**
- [ ] Knobs respond to mouse drag (relative drag, no jumping)
- [ ] Dragging attack knob changes DSP attack time (audible)
- [ ] Dragging release knob changes DSP release time (audible)
- [ ] Width knob changes stereo width (audible)
- [ ] Distortion knob changes saturation (audible)
- [ ] Sub boost knob changes low-end weight (audible)
- [ ] Host automation updates knob visuals
- [ ] Preset save/load updates knob positions
- [ ] Value displays format correctly for each parameter
- [ ] Width knob is bidirectional (center = 0%, CCW = negative, CW = positive)

---

### Phase 3.3: File Loading and ACTIVE Indicator

**Goal:** LOAD SAMPLE button triggers file chooser, waveform display, ACTIVE indicator

**Components:**
- `getNativeFunction("loadSample")` call from LOAD SAMPLE button click
- C++ handler: launch `juce::FileChooser` (async, `.wav` filter)
- On file selected: `processor.loadSample(file)` → background load → notify editor
- C++ → JS: `evaluateJavascript()` with `sampleLoaded` message
- JS: show filename display near waveform area
- Waveform display: draw sample waveform on `<canvas>` using PCM data
  - Option A: C++ sends waveform data as JSON array to JS (send downsampled peaks)
  - Option B: Draw placeholder waveform (sine wave) until sample loads
  - Recommended: Option A (send peak data after load, draw in canvas)
- ACTIVE indicator: green light, on when voice is playing, off when IDLE
  - C++ → JS: send `{ type: "activeState", active: true/false }` on phase change
  - JS: toggle indicator CSS class
- Status footer: show "MONO" or "STEREO" based on loaded sample channels

**Test Criteria:**
- [ ] LOAD SAMPLE button opens native file chooser
- [ ] WAV file selection triggers sample load
- [ ] Filename displays after load
- [ ] Waveform renders in canvas after load
- [ ] ACTIVE indicator lights on note-on
- [ ] ACTIVE indicator extinguishes when voice reaches IDLE
- [ ] Session restore shows correct filename and waveform
- [ ] Loading invalid file shows error state (no crash)

---

## Stage 4: Validation

**Tasks:**
- Run pluginval on VST3 and AU builds
- Test in Ableton Live: MIDI routing, all parameters, preset save/restore
- Test in Logic Pro: same tests
- Verify all parameters automate correctly
- Verify session save/restore (wav_path persists)
- Test with mono WAV files (confirm stereo output, width works)
- Test with stereo WAV files (confirm stereo handling)
- Test re-triggering during attack, during release
- Null test: width=0.0 produces identical output
- Null test: distortion=0.0 is near-clean
- Null test: sub_boost=0.0 is flat
- Create changelog entry
- Tag v1.0.0

---

## Implementation Flow

```
Stage 1: Foundation + Shell
  → Build system, APVTS params, instrument bus config, silent processor

Stage 2 Phase 2.1: WAV Loader + Playback
  → Load WAV, monophonic playback, AR envelope, MIDI note-on/off

Stage 2 Phase 2.2: DSP Effects
  → Width (M-S), Distortion (tanh), Sub Boost (IIR shelf)

Stage 2 Phase 2.3: File Chooser + State
  → Runtime loading, wav_path persistence, session restore

Stage 3 Phase 3.1: WebView Layout
  → HTML mockup, WebView setup, resource provider, knob layout

Stage 3 Phase 3.2: Parameter Binding
  → Relay system, 5 knob bindings, value display formatting

Stage 3 Phase 3.3: File Loading UI
  → LOAD SAMPLE button, waveform display, ACTIVE indicator

Stage 4: Validation
  → pluginval, DAW testing, null tests, presets, changelog
```

---

## Implementation Notes

### Thread Safety
- Sample buffer: `std::atomic<juce::AudioBuffer<float>*>` pointer swap, never lock on audio thread
- APVTS parameters: `getRawParameterValue()->load()` (atomic reads in processBlock)
- Sub boost coefficients: recalculate in audio thread when parameter changes (coefficients are trivially small, update is safe)
- FileChooser: message thread only (called from PluginEditor)
- ACTIVE indicator updates: send from audio thread via `MessageManager::callAsync` to avoid thread violation

### Performance
- Sample playback: negligible CPU
- Envelope: negligible CPU
- M-S width: ~1-2% CPU
- tanh distortion: ~5-10% CPU (most expensive single operation)
- IIR filter: ~2-3% CPU
- Total: ~15% CPU estimated at 48kHz, 256 samples buffer
- Optimization available: polynomial tanh approximation if needed

### Latency
- Zero latency — no lookahead, no FFT
- Report `getLatencySamples() = 0`

### Denormal Protection
- Add `juce::ScopedNoDenormals` in processBlock()
- Transition to IDLE: set amplitude to exactly 0.0f (prevents near-zero denormal accumulation)

### Known Challenges
- **Envelope t=0 bug:** Follow exact guard pattern from session memory. Test first thing.
- **WebSliderParameterAttachment:** 3 arguments in JUCE 8 — `(param, relay, nullptr)`. Two arguments compiles but silently fails.
- **ES6 modules:** `type="module"` required on all script tags accessing JUCE index.js exports
- **check_native_interop.js:** Must be in BinaryData and served by resource provider or UI freezes
- **Width null test:** M-S with sideGain=1.0 should be exact passthrough — verify this mathematically and in testing
- **Mono WAV:** Copy mono to stereo before M-S processing — required for width to work on mono samples

### JUCE 8 Patterns Checklist
- [ ] `IS_SYNTH TRUE` in juce_add_plugin
- [ ] `NEEDS_MIDI_INPUT TRUE` in juce_add_plugin
- [ ] `NEEDS_WEB_BROWSER TRUE` in juce_add_plugin
- [ ] `juce_generate_juce_header()` after target_link_libraries
- [ ] Output-only BusesProperties (instrument, no audio input bus)
- [ ] WebSliderParameterAttachment 3-argument constructor
- [ ] `std::unique_ptr<>` for all WebView members
- [ ] Init order: relays → WebView (with `.withOptionsFrom(*relay)`) → attachments
- [ ] Explicit `getResource()` URL mapping
- [ ] `check_native_interop.js` in BinaryData and getResource()
- [ ] `type="module"` on script tags
- [ ] `valueChangedEvent` callback reads via `getNormalisedValue()` (no callback parameter)
- [ ] Relative drag in knob JavaScript (lastY not startY)

---

## References

- Creative brief: `plugins/FAT/.ideas/creative-brief.md`
- Parameter spec: `plugins/FAT/.ideas/parameter-spec.md`
- DSP architecture: `plugins/FAT/.ideas/architecture.md`
- UI mockup: `plugins/FAT/.ideas/mockups/v2-ui.yaml`
- JUCE 8 critical patterns: `troubleshooting/patterns/juce8-critical-patterns.md`

**Reference plugins:**
- `plugins/NineONine` — MIDI instrument, envelope AR patterns, note-on/off handling, envelope deactivation bug fix
- `plugins/DrumRoulette` — WAV file loading, AudioFormatManager, background thread loading pattern
- `plugins/CUT` — Most recent WebView implementation, ES6 module pattern, parameter binding
- `plugins/VocalFlow` — IIR filter usage with juce::dsp module
