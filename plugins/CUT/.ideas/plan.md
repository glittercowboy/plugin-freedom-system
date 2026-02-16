# CUT - Implementation Plan

**Date:** 2026-02-16
**Complexity Score:** 3.2 (Formally Complex — but low actual implementation risk)
**Strategy:** Phase-based implementation (score >= 3.0 per formula)

---

## Complexity Factors

- **Parameters:** 1 user-facing parameter → 1 / 5 = 0.2 (capped at 2.0) = **0.2**
- **Algorithms:** 3 DSP components = **3**
  - Soft Clipper / WaveShaper (tanh transfer function + output gain + tone filter)
  - Downward Expander (custom: envelope follower + gain computer + soft knee + makeup gain + soft clip)
  - Dry/Wet Mixer (juce::dsp::DryWetMixer)
- **Complexity Features:** 0 points
  - No feedback loops
  - No FFT/frequency-domain processing
  - No multiband processing
  - No LFO/modulation systems
  - No external MIDI control
- **Total:** 0.2 + 3 + 0 = **3.2** (capped at 5.0)

**Note:** While the formula classifies this as "Complex" (score >= 3.0), the actual implementation risk is LOW. All internal DSP parameters are compile-time constants, the only user parameter is a simple linear dry/wet blend, and all 3 DSP components are straightforward. The phase-based plan below reflects this reality with very lean phases.

---

## Stages

- Stage 0: Research & Planning ✓
- Stage 1: Foundation (project structure, CMake, BusesProperties) ← Next
- Stage 2: Shell (APVTS parameters, processor scaffolding)
- Stage 3: DSP (phased — 2 phases)
- Stage 3: GUI (phased — 2 phases)
- Stage 3: Validation (presets, pluginval, changelog)

---

## Stage 3: DSP Phases

### Phase 4.1: Core Processing (Overdrive + Dry/Wet)

**Goal:** Implement the WaveShaper (overdrive stage) and DryWetMixer. Verify CUT parameter controls dry/wet blend correctly with audible soft clipping at CUT = 1.0.

**Components:**
- `juce::dsp::DryWetMixer<float>` — capture dry signal, blend with processed wet signal
- `juce::dsp::WaveShaper<float>` — tanh soft clipper (unity drive)
- `juce::dsp::Gain<float>` — -1.0 dB post-waveshaper output attenuation
- Tone filter: `juce::dsp::IIR::Filter<float>` configured as high-shelf at 20kHz (via `juce::dsp::ProcessorDuplicator` for stereo)
- `juce::SmoothedValue<float>` for CUT parameter (prevents clicking during automation)
- `juce::ScopedNoDenormals` in processBlock

**Signal flow for this phase:**
```
Input → DryWetMixer (push dry) → WaveShaper → Gain (-1.0dB) → Tone Filter → [skip expander] → DryWetMixer (mix) → Output
```

**Test Criteria:**
- [ ] Plugin loads in DAW without crashes
- [ ] At CUT = 0.0: audio passes through unprocessed (dry only)
- [ ] At CUT = 1.0: soft clipping audible on loud transients (full-scale sine → rounded output)
- [ ] At CUT = 0.5: smooth blend between dry and processed
- [ ] No clicks or pops when sweeping CUT parameter
- [ ] CPU usage < 10% single core at 48kHz

---

### Phase 4.2: Expander (Envelope + Gain Computer)

**Goal:** Add the downward expander between the tone filter and dry/wet mixer blend. Verify tightening effect on drum material.

**Components:**
- Custom expander — envelope follower (peak detection, linked stereo)
- Custom expander — gain computer with soft knee (0.80:1 ratio, -50dB threshold, 1.0dB knee)
- Makeup gain: fixed -10.0 dB (0.3162 linear scalar)
- Soft output clip: tanh-based limiter after makeup gain
- Release coefficient: `exp(-1.0f / (sampleRate * 0.098f))` — recalculated in prepareToPlay

**Signal flow for this phase:**
```
Input → DryWetMixer (push dry) → WaveShaper → Gain (-1.0dB) → Tone Filter
      → Expander (envelope + gain) → Makeup Gain (-10dB) → Soft Clip
      → DryWetMixer (mix with CUT) → Output
```

**Test Criteria:**
- [ ] Expander reduces gain on signals below -50dB threshold
- [ ] Noise floor is tightened — tail of drum hits is attenuated
- [ ] Instant attack (0ms): gain reduction starts immediately on transient leading edge
- [ ] 98ms release: gain smoothly recovers after transient without audible pumping
- [ ] Soft knee: gain transitions smoothly around -50dB threshold (no zipper noise)
- [ ] -10dB makeup gain applied correctly (fully wet signal is quieter than dry)
- [ ] Soft output clip prevents output saturation from makeup stage
- [ ] Full signal chain works end-to-end with CUT blending dry vs. full chain

---

## Stage 3: GUI Phases

### Phase 5.1: Layout and Basic Controls

**Goal:** Integrate WebView UI with one giant CUT knob, minimal white-and-black aesthetic as described in creative brief.

**Components:**
- WebView HTML: single knob centered, "CUT" label in bottom-left corner
- Black knob, white background, bold utilitarian typography
- WebView setup in PluginEditor.h/cpp with `juce::WebBrowserComponent`
- CMakeLists.txt: `NEEDS_WEB_BROWSER TRUE`, `JUCE_WEB_BROWSER=1`, binary data resources
- `juce::WebSliderRelay` for CUT parameter
- `check_native_interop.js` included in binary data (see juce8-critical-patterns.md Pattern 13)

**Test Criteria:**
- [ ] WebView window opens with correct plugin size
- [ ] Single large knob visible, centered in white background
- [ ] "CUT" label visible in bottom-left corner
- [ ] Black knob, clean white background — no extra UI elements
- [ ] UI matches creative brief aesthetic (minimal, bold, utilitarian)

---

### Phase 5.2: Parameter Binding and Interaction

**Goal:** Two-way CUT parameter communication between WebView knob and DSP.

**Components:**
- `juce::WebSliderParameterAttachment` — bind CUT APVTS parameter to WebSliderRelay (3-parameter constructor with `nullptr` for undoManager — see juce8-critical-patterns.md Pattern 12)
- JavaScript: `getSliderState("CUT")` imported via ES6 module (Pattern 21)
- Relative drag implementation for knob interaction (Pattern 16)
- `valueChangedEvent.addListener(() => { const v = state.getNormalisedValue(); ... })` — no params in callback (Pattern 15)
- `type="module"` on script tags (Pattern 21)

**Test Criteria:**
- [ ] Dragging knob changes DSP dry/wet blend in real-time
- [ ] Knob position restores correctly on session reload
- [ ] Host automation of CUT parameter updates knob visual
- [ ] Preset changes update knob to correct position
- [ ] Knob uses relative drag (drag up = increase, drag down = decrease)
- [ ] No clicks or pops when sweeping knob

---

## Implementation Flow

```
Stage 1: Foundation
  - CMakeLists.txt with juce_add_plugin, juce_generate_juce_header
  - BusesProperties: stereo in/out effect (not synth)
  - Plugin code: "CUTX" (4-char plugin code)

Stage 2: Shell
  - APVTS with CUT parameter (0.0-1.0, default 0.5)
  - PluginProcessor scaffolding (empty processBlock)

Stage 3: DSP
  - Phase 4.1: WaveShaper + Gain + Tone Filter + DryWetMixer
  - Phase 4.2: Expander + Makeup Gain + Soft Output Clip

Stage 3: GUI
  - Phase 5.1: WebView layout (one knob, white/black aesthetic)
  - Phase 5.2: CUT parameter binding (relay, attachment, JS events)

Stage 3: Validation
  - Preset: "Default" (CUT = 0.5)
  - pluginval testing (VST3 + AU)
  - CHANGELOG.md
  - NOTES.md update
```

---

## Implementation Notes

### Thread Safety
- CUT parameter: `parameters.getRawParameterValue("CUT")->load()` on audio thread (atomic read)
- `juce::SmoothedValue<float> smoothedCut` — update in processBlock, reset in prepareToPlay
- Expander envelope state (float member variable) — updated only on audio thread, no cross-thread access

### Performance
- WaveShaper tanh: < 2% CPU (modern CPUs have fast tanh via hardware approximation)
- IIR tone filter: < 1% CPU
- Custom expander: < 3% CPU (simple per-sample arithmetic)
- DryWetMixer: < 1% CPU
- **Total estimated: < 5% single core at 48kHz stereo** — trivially light plugin

### Latency
- Zero latency — no lookahead, no FFT, no delay-based processing
- `getLatencySamples()` returns 0
- No host compensation required

### Denormal Protection
- `juce::ScopedNoDenormals` at top of processBlock
- Expander envelope: add minimum floor: `envelope = std::max(envelope, 1e-10f)` to prevent denormal accumulation during long silences
- All juce::dsp components handle denormals internally

### Known Challenges
- **-10.0 dB makeup gain:** At CUT = 1.0, fully wet signal is significantly quieter than dry. At CUT = 0.5, linear blend results in ~-5 dB level drop vs. dry-only. This is faithful to the Logic Pro preset specification but should be validated aurally during implementation.
- **0ms attack:** Instant envelope attack means the expander reacts immediately to loud transients. Verify there is no zipper noise or artifacts on fast transient material.
- **Tone filter at 20kHz:** Near Nyquist at 44.1kHz — verify IIR biquad is stable at this frequency. Consider using first-order lowpass instead of high-shelf if numerical issues arise.

### JUCE 8 Critical Patterns Applied
- Pattern 1: `juce_generate_juce_header()` after `target_link_libraries` in CMake
- Pattern 4: BusesProperties with stereo in + stereo out (effect, not synth)
- Pattern 9: `NEEDS_WEB_BROWSER TRUE` in juce_add_plugin
- Pattern 11: WebView members as `std::unique_ptr`, construction order: relay → webview → attachment
- Pattern 12: `WebSliderParameterAttachment` with 3 parameters (include `nullptr` for undoManager)
- Pattern 13: Include `check_native_interop.js` in binary data + serve in resource provider
- Pattern 15: `valueChangedEvent` callback takes no parameters — call `getNormalisedValue()` inside
- Pattern 16: Relative drag for knob interaction (lastY delta, not startY absolute)
- Pattern 17: All juce::dsp components use `prepare(spec)` + `process(context)` pattern
- Pattern 21: `type="module"` on script tags, `import { getSliderState }` from index.js

---

## References

- Creative brief: `plugins/CUT/.ideas/creative-brief.md`
- Parameter spec: `plugins/CUT/.ideas/parameter-spec.md`
- DSP architecture: `plugins/CUT/.ideas/architecture.md`

**Reference plugins:**
- GainKnob — one-knob WebView pattern, single parameter relay/attachment, minimal UI
- AutoClip — hard clipper / gain plugin, stereo effect processing, `juce::ScopedNoDenormals` pattern
