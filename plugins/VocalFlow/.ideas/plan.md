# VocalFlow - Implementation Plan

**Date:** 2026-02-14
**Complexity Score:** 5.0 (Complex — capped)
**Strategy:** Phase-based implementation

---

## Complexity Factors

- **Parameters:** 4 parameters (4/5 = 0.8 points, capped at 2.0) = **0.8**
- **Algorithms:** 4 DSP components = **4.0**
  - Smoothe: custom FFT-based spectral resonance suppressor (or filterbank fallback)
  - UpComp: custom upward compressor (envelope follower + gain computer)
  - Drive: juce::dsp::WaveShaper with piecewise gain trim + asymmetric tanh saturation
  - Room: juce::dsp::Reverb + juce::dsp::DelayLine pre-delay + juce::dsp::DryWetMixer
- **Features:** 1 point
  - FFT/frequency domain processing: Smoothe module uses juce::dsp::FFT for spectral analysis (+1)
- **Total:** 0.8 + 4.0 + 1.0 = 5.8 → **capped at 5.0**

---

## Stages

- Stage 0: Research & Planning ✓
- Stage 1: Foundation — Next
- Stage 2: Shell (APVTS parameters)
- Stage 3: DSP — 2 phases
- Stage 3: GUI — 2 phases
- Stage 3: Validation (presets, pluginval, changelog)

---

## Stage 3: DSP Phases

### Phase 4.1: Core Processing (Room + Drive + UpComp)

**Goal:** Implement the three lower-risk modules (Room, Drive, UpComp) and validate end-to-end audio signal flow through all four module positions. Smoothe is a passthrough in this phase.

**Components:**
- SMOOTHE module: passthrough (no processing, parameter read but ignored)
- UPCOMP module: custom RMS envelope follower + upward gain computer
  - Envelope follower with attack (10 ms) / release (100 ms) smoothing
  - Gain computer: expand-below-threshold logic (see architecture.md algorithm)
  - Macro curve: threshold maps to −6 to −30 dBFS, ratio 1.0–2.5:1
- DRIVE module: piecewise gain + juce::dsp::WaveShaper
  - Zone 1 (0.0–0.5): clean gain trim −6 dB to 0 dB
  - Zone 2 (0.5–1.0): asymmetric tanh saturation with DC offset for even harmonics
  - Parameter smoothing over 10 ms to prevent zipper noise
- ROOM module: juce::dsp::Reverb + juce::dsp::DelayLine + juce::dsp::DryWetMixer
  - Pre-delay: DelayLine 0–20 ms (mapped from ROOM parameter)
  - Reverb: roomSize 0.10–0.45, damping fixed 0.6, width 0.8
  - Wet proportion: 0.0–0.35 (conservative — room stays behind vocal)
  - DryWetMixer with setWetLatency() for pre-delay compensation

**Test Criteria:**
- [ ] Plugin loads in DAW without crashes
- [ ] Audio passes through cleanly at defaults (SMOOTHE=0.3 passthrough, UPCOMP=0.3, DRIVE=0.5 unity, ROOM=0.2)
- [ ] UPCOMP=0.0 produces no gain change; increasing knob raises quiet passages
- [ ] DRIVE below 0.5 attenuates signal; at 0.5 = unity; above 0.5 adds warmth without harsh distortion
- [ ] ROOM=0.0 produces no reverb; increasing knob adds proportional room ambience
- [ ] ROOM=0.2 (default) audible as subtle air on vocal; ROOM=1.0 is small room but not washy
- [ ] Pre-delay timing correct: short transient test tone shows delay corresponds to ROOM value
- [ ] No audio dropouts, clicks, or glitches during parameter changes
- [ ] `juce::ScopedNoDenormals` active in processBlock

---

### Phase 4.2: Smoothe Module

**Goal:** Implement the Smoothe dynamic resonance suppressor. Start with the filterbank approach to validate concept and macro behavior; optionally upgrade to FFT if filterbank quality is insufficient.

**Components:**

**Option A: Filterbank implementation (recommended starting point)**
- 12 dynamic notch filters at fixed vocal problem frequencies:
  - 250 Hz, 315 Hz, 400 Hz (low-mid muddiness)
  - 800 Hz, 1 kHz, 1.6 kHz, 2.5 kHz, 3.15 kHz (presence/nasal)
  - 4 kHz, 5 kHz, 6.3 kHz, 8 kHz (upper harshness)
- Per-band RMS envelope follower detecting signal level in each band
- Notch depth driven by: how much the band level exceeds a smoothed reference (detection threshold)
- SMOOTHE macro drives: threshold sensitivity, max notch depth (0–6 dB), attack/release speed
- Implementation: 12x `juce::dsp::IIR::Filter<float>` processors in band-split configuration

**Option B: FFT-based implementation (optional upgrade)**
- 1024-point FFT at 50% overlap (overlap-add synthesis)
- Per-bin magnitude comparison to smoothed spectral envelope
- Vocal frequency weighting applied to sensitivity
- SMOOTHE macro drives: threshold offset, max attenuation (0–12 dB), time constants
- Implementation: `juce::dsp::FFT` + custom overlap-add buffer management
- Reports latency via `getLatencySamples()` when SMOOTHE > 0.0
- Bypass at SMOOTHE=0.0 (early return, zero CPU cost)

**Test Criteria:**
- [ ] SMOOTHE=0.0 produces no processing (exact passthrough)
- [ ] Notch/suppression is audible only on problem frequencies with a resonant test tone (sine sweep test)
- [ ] Suppression is dynamic — attenuates resonant peaks but not broadband content
- [ ] SMOOTHE at 0.3 (default) applies subtle, transparent correction on a vocal recording
- [ ] SMOOTHE at 1.0 applies clearly audible suppression on a harsh vocal source
- [ ] No artifacts (pre-ringing, zipper noise) at any SMOOTHE value
- [ ] (FFT only) Latency reported correctly via getLatencySamples(), host compensates

---

## Stage 3: GUI Phases

### Phase 5.1: Layout and Basic Controls

**Goal:** Integrate UI mockup into the plugin and bind all four knob controls to JUCE WebView relay system.

**Components:**
- Copy v[N]-ui.html to `Source/ui/public/index.html`
- Update PluginEditor.h with WebView members using `std::unique_ptr` (critical pattern #11)
- Update PluginEditor.cpp with construction order: relays → WebView → attachments (critical pattern #11)
- Configure CMakeLists.txt: `juce::juce_gui_extra`, `JUCE_WEB_BROWSER=1`, `NEEDS_WEB_BROWSER TRUE`
- Add `js/juce/index.js` and `js/juce/check_native_interop.js` to BinaryData sources
- Four `WebSliderRelay` instances: SMOOTHE, UPCOMP, DRIVE, ROOM
- Four `WebSliderParameterAttachment` instances with nullptr third arg (critical pattern #12)
- Resource provider with explicit URL mapping (critical pattern #8)

**Test Criteria:**
- [ ] WebView window opens at correct plugin size
- [ ] All four knobs visible and styled correctly matching mockup
- [ ] Labels (Smoothe, Upward, Drive, Room) display correctly
- [ ] Background and styling render without corruption
- [ ] Plugin loads in both VST3 and AU formats

---

### Phase 5.2: Parameter Binding and Interaction

**Goal:** Two-way parameter communication — knob drag changes DSP parameters; host automation and preset changes update knob visuals.

**Components:**
- JavaScript knob drag: relative drag implementation (critical pattern #16 — use `lastY` delta, not `startY`)
- `getSliderState()` from ES6 module import with `type="module"` (critical pattern #21)
- `valueChangedEvent.addListener(() => { const value = state.getNormalisedValue(); ... })` (critical pattern #15)
- Two-way binding: mouse drag → `setValue()`, host automation → `valueChangedEvent` → visual update
- Value display formatting: show current value as percentage label on hover/drag
- Default knob visual positions correspond to parameter defaults (SMOOTHE=0.3, UPCOMP=0.3, DRIVE=0.5, ROOM=0.2)

**Test Criteria:**
- [ ] Dragging each knob changes the corresponding DSP parameter
- [ ] Host automation (Ableton automation lane) updates knob visual in real-time
- [ ] Loading a preset updates all four knob positions correctly
- [ ] Double-click resets each knob to its default value (if implemented)
- [ ] Knob values display correctly throughout full range (0.0 to 1.0 shown as 0% to 100%)
- [ ] No lag or visual glitches during rapid parameter changes

---

### Implementation Flow

- Stage 1: Foundation — project structure + CMakeLists.txt
- Stage 2: Shell — APVTS with 4 float parameters
- Stage 3: DSP — 2 phases
  - Phase 4.1: Core Processing (Room + Drive + UpComp with Smoothe passthrough)
  - Phase 4.2: Smoothe Module (filterbank first, FFT optional upgrade)
- Stage 3: GUI — 2 phases
  - Phase 5.1: Layout and basic controls
  - Phase 5.2: Parameter binding and interaction
- Stage 3: Validation — presets, pluginval, changelog

---

## Implementation Notes

### Thread Safety
- All parameter reads use `parameters.getRawParameterValue("ID")->load()` (atomic float reads on audio thread)
- Smoothe envelope state (per-bin or per-band): audio thread only, no shared access
- UpComp envelope state: audio thread only
- No custom thread communication needed (APVTS handles all UI↔audio thread messaging)

### Performance
- Phase 4.1 (no Smoothe FFT): ~15–20% CPU at 48 kHz, 128-sample buffer
- Phase 4.2 with filterbank Smoothe: ~20–25% CPU
- Phase 4.2 with FFT Smoothe: ~30–40% CPU — benchmark before committing
- Optimize: bypass Smoothe processing entirely at SMOOTHE=0.0 (early return in processBlock)
- Optimize: bypass Room reverb at ROOM=0.0 (skip reverb processing when wet proportion = 0)

### Latency
- Without FFT Smoothe: 0 samples additional latency → `getLatencySamples()` returns 0
- With FFT Smoothe (Option B): 512 samples lookahead → `getLatencySamples()` returns 512 when SMOOTHE > 0.0
- Filterbank Smoothe (Option A): 0 additional latency
- Room pre-delay: handled by DryWetMixer internal compensation — NOT added to getLatencySamples()

### Denormal Protection
- `juce::ScopedNoDenormals noDenormals` at top of processBlock (covers all DSP processing)
- UpComp envelope follower: add `+ 1e-25f` to RMS accumulator if denormals observed in testing

### Known Challenges

1. **Smoothe filterbank frequency isolation:** Notch filters at adjacent frequencies may interact. Use moderate Q values (Q ≈ 2.0) to keep notches narrow but not so sharp they create ringing artifacts.

2. **UpComp gain stability:** Upward compressor can over-boost very quiet signals (noise floor). Add a noise gate threshold (e.g., only apply upward gain above −60 dBFS) to prevent noise uplift when signal is silent.

3. **Drive zone boundary:** Smooth transition at DRIVE=0.5 (clean/saturation boundary) is critical. Test this boundary carefully for clicking or tonal discontinuity. Apply 10 ms parameter smoothing across the transition.

4. **Room pre-delay implementation:** `setWetLatency()` must be called in `prepareToPlay()` with the correct pre-delay sample count at maximum pre-delay (20 ms). If called in `processBlock()` with varying values, DryWetMixer may exhibit artifacts. Set max latency in `prepareToPlay()`, adjust actual pre-delay via DelayLine only.

5. **WebSliderParameterAttachment nullptr:** All four attachments require explicit `nullptr` as third argument (critical pattern #12). Omitting this compiles without error but produces frozen knobs.

### Module Order Decision
Implementing Phase 4.1 before Phase 4.2 (Smoothe last) reduces risk by ensuring the three simpler modules are functional and testable before tackling the most complex DSP. This approach also validates the overall plugin architecture and bus configuration before the high-risk Smoothe component is added.

---

## References

- Creative brief: `plugins/VocalFlow/.ideas/creative-brief.md`
- Parameter spec: `plugins/VocalFlow/.ideas/parameter-spec.md`
- DSP architecture: `plugins/VocalFlow/.ideas/architecture.md`
- Similar plugins for reference:
  - `plugins/FlutterVerb/Source/PluginProcessor.cpp` — juce::dsp::Reverb + DryWetMixer + setWetLatency pattern
  - `plugins/DriveVerb/Source/PluginProcessor.cpp` — tanh waveshaping + IIR filter + ProcessSpec pattern
  - `plugins/GainKnob/Source/` — WebView relay system + parameter attachment reference

