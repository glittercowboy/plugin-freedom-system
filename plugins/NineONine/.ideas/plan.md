# NineONine - Implementation Plan

**Date:** 2026-02-15
**Complexity Score:** 5.0 (capped) (Complex)
**Strategy:** Phase-based implementation

---

## Complexity Factors

**Parameters:** 70 parameters (70/5 = 14.0 → capped at 2.0) = **2.0**

**Algorithms:** 9 DSP components = **9**
- Kick synthesizer (sine oscillator + pitch sweep + click transient)
- Snare synthesizer (tone oscillator + filtered noise)
- Hi-hat synthesizer (6 square wave oscillators + HPF)
- Clap synthesizer (4 sequential noise bursts)
- Tom synthesizer (shared architecture, 3 instances)
- RimShot / Crash / Ride synthesizers (2-3 variations)
- 8-Bit Crusher (drive + quantization + sample-and-hold)
- Tube Drive (asymmetric tanh waveshaping + tone shelving)
- JUNO Chorus (BBD delay lines + dual LFO)
- Slap Delay (circular buffer + tone filter)

**Note:** Algorithm count exceeds cap when combined with param score. Score capped at 5.0.

**Features:** +1 modulation system (JUNO chorus LFO), +1 external MIDI routing (11-voice GM map)

**Total before cap:** 2.0 + 9 + 2 = 13.0 → **capped at 5.0**

---

## Stages

- Stage 0: Research and Planning - COMPLETE (this document)
- Stage 1: Foundation (CMakeLists.txt, APVTS, plugin shell)
- Stage 2: DSP - 3 phases
- Stage 3: GUI - 3 phases
- Stage 4: Validation (presets, pluginval, changelog)

---

## Stage 1: Foundation

**Goal:** Working plugin shell with all 70 parameters registered, MIDI routing table in place, no audio output yet

**Components:**
- CMakeLists.txt with IS_SYNTH, NEEDS_MIDI_INPUT, NEEDS_WEB_BROWSER
- juce_add_plugin with correct flags (see architecture.md JUCE patterns)
- PluginProcessor.h/cpp with BusesProperties (output-only, stereo)
- APVTS with all 70 parameters (use loop for voice parameters)
- MIDI note-to-voice lookup table (11 entries: GM note numbers)
- Silent processBlock (MIDI parsing only, no audio output)
- VoiceState struct skeleton (envelope state machine, no synthesis yet)

**CRITICAL CMake flags:**
```cmake
juce_add_plugin(NineONine
    COMPANY_NAME "PluginFreedom"
    PLUGIN_MANUFACTURER_CODE Plfr
    PLUGIN_CODE NiON
    FORMATS VST3 AU Standalone
    PRODUCT_NAME "NineONine"
    IS_SYNTH TRUE
    NEEDS_MIDI_INPUT TRUE
    NEEDS_WEB_BROWSER TRUE
)
```

**APVTS parameter naming convention:**
- Global: `"MasterLevel"`, `"FXMode"`, `"FXMix"`
- Per-voice: `"V0_Level"` through `"V10_Decay"` (programmatic generation)
- FX modes: `"FX8_BitDepth"`, `"FXTube_Drive"`, etc.

**Voice names array (for programmatic APVTS):**
```cpp
static const char* VOICE_NAMES[11] = {
    "Kick", "Snare", "RimShot", "Clap",
    "LowTom", "MidTom", "HiTom",
    "ClosedHat", "OpenHat", "Ride", "Crash"
};
// Parameter IDs: "V0_Level", "V1_Level", ... "V10_Decay"
// Use: juce::String("V") + juce::String(v) + "_Level"
```

**MIDI lookup table:**
```cpp
static const int GM_NOTE_TO_VOICE[128] = { /* -1 for unmapped */ };
// Populated: 36=0(Kick), 38=1(Snare), 37=2(RimShot), 39=3(Clap),
//            45=4(LowTom), 47=5(MidTom), 50=6(HiTom),
//            42=7(ClosedHat), 46=8(OpenHat), 51=9(Ride), 49=10(Crash)
```

**Test Criteria (Stage 1):**
- [ ] Plugin builds for VST3 and AU without errors
- [ ] Plugin loads in DAW without crashes
- [ ] Plugin appears in instruments category (not effects)
- [ ] MIDI input routes to plugin (no audio output yet is OK)
- [ ] All 70 APVTS parameters visible in DAW automation lane
- [ ] Plugin shell is silent (no audio, no crashes)

---

## Stage 2: DSP Phases

### Phase 3.1: Core Voice Synthesis (Kick, Snare, ClosedHat)

**Goal:** First three voices producing authentic 909-like sounds, validating synthesis architecture

**Components:**
- VoiceState struct with per-voice DSP state fields
- Exponential envelope engine (Attack linear ramp + Decay exponential)
- KickVoice: Sine oscillator + exponential pitch sweep + click transient
- SnareVoice: Tone oscillator + bandpass-filtered noise
- ClosedHatVoice: 6 square wave oscillators + highpass filter
- Master bus accumulation (voices sum to stereo output)
- Per-voice level and pan (equal-power panning)
- MasterLevel applied post-sum
- juce::ScopedNoDenormals in processBlock()

**Synthesis targets:**
- Kick: Start ~160Hz, sweep to ~50Hz, 0.5s decay, click at transient onset
- Snare: ~185Hz tone (short decay) + 1.5kHz noise (slightly longer), 0.2s total
- ClosedHat: 400Hz base × 6 inharmonic ratios, HPF at 7kHz, 0.05s decay

**Biquad filter for snare/hat:**
```cpp
// Use juce::dsp::IIR::Filter in each voice
// Snare bandpass: juce::dsp::IIR::Coefficients<float>::makeBandPass(sampleRate, 1500.0f, 2.0f)
// Hat highpass: juce::dsp::IIR::Coefficients<float>::makeHighPass(sampleRate, 7000.0f, 0.707f)
// Call filter.prepare(spec) in prepareToPlay, filter.processSample(x) per sample
```

**Test Criteria:**
- [ ] Plugin produces audio when C1(36), D1(38), F#1(42) MIDI notes received
- [ ] Kick: deep thump with pitch sweep, ~0.5s decay audible
- [ ] Snare: short snap with noise, ~0.2s audible
- [ ] Closed Hat: metallic burst, ~0.05s audible
- [ ] Multiple simultaneous notes produce simultaneous audio (polyphony)
- [ ] Velocity scaling audible (harder hits = louder)
- [ ] No clicks, pops, or discontinuities
- [ ] juce::ScopedNoDenormals in place (verify no denormal CPU spikes)

---

### Phase 3.2: Remaining Voices (Full Kit)

**Goal:** All 11 voices implemented, complete GM drum kit playable

**Implementation order:**
1. OpenHatVoice (same as ClosedHat, longer decay + choke group)
2. ClapVoice (4-burst state machine)
3. LowTomVoice (sine sweep, ~120Hz→80Hz, 0.4s)
4. MidTomVoice (sine sweep, ~170Hz→120Hz, 0.3s)
5. HiTomVoice (sine sweep, ~220Hz→160Hz, 0.25s)
6. RimShotVoice (noise burst + bandpass, 0.1s)
7. RideVoice (6-oscillator, 0.8s, different HPF tuning)
8. CrashVoice (6-oscillator + noise, 1.2s)

**Choke group (OpenHat → ClosedHat):**
```cpp
// In processBlock, after iterating MIDI:
if (noteToVoice[note] == VOICE_CLOSEDHAT)
{
    voices[VOICE_OPENHAT].triggerChoke();  // fast 5ms fade
}
voices[noteToVoice[note]].trigger(velocity);
```

**Clap burst timing:**
```cpp
// ClapVoice state:
// elapsedSamples compared against burst start times
// burstStarts[4] = {0, (int)(0.006*sr), (int)(0.012*sr), (int)(0.018*sr)}
```

**Tom voice simplification:** LowTom, MidTom, HiTom share the same code path (TomVoice class)
- Instantiate 3 times with different base frequency parameters
- V4_Tune, V5_Tune, V6_Tune apply additional semitone offset

**Test Criteria:**
- [ ] All 11 GM notes produce correct sounds (C1=Kick, D1=Snare, etc.)
- [ ] Open hat: longer decay than closed hat
- [ ] Closed hat triggers choke open hat immediately
- [ ] Clap: audible layered burst character (not just single noise hit)
- [ ] Toms: descending pitch from HiTom → MidTom → LowTom
- [ ] Rim shot: sharp crack, very short
- [ ] Ride: long metallic sustain
- [ ] Crash: bright metallic wash with long tail
- [ ] All per-voice Tune parameters shift pitch correctly
- [ ] All per-voice Decay parameters affect length correctly
- [ ] Full 11-voice simultaneous playback produces no artifacts

---

### Phase 3.3: FX Module

**Goal:** All 4 FX modes working, FXMode switching, FXMix dry/wet blend

**Implementation order (simplest to most complex):**
1. FX routing skeleton (FXMode read, if/else dispatch, FXMix DryWetMixer)
2. Tube Drive (tanh waveshaper + tone shelf IIR)
3. Slap Delay (circular buffer + tone LP filter)
4. 8-Bit Crusher (quantize + sample-and-hold)
5. JUNO Chorus (BBD delay lines + LFO)

**All 4 FX processors prepared in prepareToPlay (always):**
```cpp
void prepareToPlay(double sr, int blockSize) override
{
    juce::dsp::ProcessSpec spec;
    spec.sampleRate = sr;
    spec.maximumBlockSize = (juce::uint32)blockSize;
    spec.numChannels = 2;

    dryWetMixer.prepare(spec);
    tubeDrive.prepare(spec);
    slapDelay.prepare(spec);
    bitCrusher.prepare(spec);
    junoChorus.prepare(spec);

    // Reset all
    dryWetMixer.reset();
    tubeDrive.reset();
    slapDelay.reset();
    bitCrusher.reset();
    junoChorus.reset();
}
```

**FX dispatch per processBlock:**
```cpp
int fxMode = (int)*parameters.getRawParameterValue("FXMode");

// Capture dry before FX
dryWetMixer.pushDrySamples(audioBlock);

// Process active FX
switch (fxMode) {
    case 0: bitCrusher.process(context);  break;
    case 1: tubeDrive.process(context);   break;
    case 2: junoChorus.process(context);  break;
    case 3: slapDelay.process(context);   break;
}

// Blend dry/wet
dryWetMixer.mixWetSamples(audioBlock);
```

**JUNO Chorus delay line setup:**
```cpp
// In prepareToPlay:
// Max delay = 20ms at max sample rate
// 384000 * 0.020 = 7680 samples
delayLineL.prepare(spec);
delayLineL.setMaximumDelayInSamples(7680);
delayLineR.prepare(spec);
delayLineR.setMaximumDelayInSamples(7680);
```

**Test Criteria:**
- [ ] FXMode 0 (8-Bit): Bit crushing audible, reduces quality with low BitDepth
- [ ] FXMode 1 (Tube Drive): Saturation character audible with Drive knob
- [ ] FXMode 2 (JUNO Chorus): Stereo widening and modulation audible
- [ ] FXMode 3 (Slap Delay): Short echo audible with Time/Feedback knobs
- [ ] FXMode switching mid-playback: No clicks or discontinuities
- [ ] FXMix = 0.0: Fully dry signal (FX bypassed)
- [ ] FXMix = 1.0: Fully wet signal (only FX output)
- [ ] FXMix = 0.5: Blended output from both
- [ ] All per-FX parameters affect sound correctly

---

## Stage 3: GUI Phases

### Phase 4.1: Layout and Basic Controls

**Goal:** WebView UI window open with 909-inspired dark industrial layout

**Components:**
- Copy designed HTML mockup to `Source/ui/public/index.html`
- WebView setup in PluginEditor.h/cpp
- CMakeLists.txt binary data resources (index.html, js/juce/index.js, check_native_interop.js)
- Resource provider with explicit URL mapping (see juce8-critical-patterns.md pattern 8)
- Plugin editor sized to fit drum kit layout

**UI layout approach:**
- Dark background (#1a1a1a or similar industrial dark)
- 11 drum pads or voice panels arranged in a grid
- FX section at bottom or side with 4 mode buttons and parameter knobs
- Master section (MasterLevel, FXMix)
- Per-voice: 5 knobs (Level, Pan, Tune, Attack, Decay) per voice panel

**CMakeLists binary data:**
```cmake
juce_add_binary_data(NineONine_UIResources
    SOURCES
        Source/ui/public/index.html
        Source/ui/public/js/juce/index.js
        Source/ui/public/js/juce/check_native_interop.js
)
```

**PluginEditor resource handler (explicit mapping):**
```cpp
if (url == "/" || url == "/index.html")
    return makeResource(BinaryData::index_html, BinaryData::index_htmlSize, "text/html");
if (url == "/js/juce/index.js")
    return makeResource(BinaryData::index_js, BinaryData::index_jsSize, "text/javascript");
if (url == "/js/juce/check_native_interop.js")
    return makeResource(BinaryData::check_native_interop_js, BinaryData::check_native_interop_jsSize, "text/javascript");
```

**Test Criteria:**
- [ ] WebView window opens at correct size
- [ ] Background and styling render correctly (dark industrial theme)
- [ ] 11 voice panels visible
- [ ] FX section visible with 4 mode buttons
- [ ] Master section visible
- [ ] No blank white screen or frame load errors

---

### Phase 4.2: Parameter Binding and Interaction

**Goal:** All 70 parameters bound to UI controls, two-way communication working

**WebView member initialization (CRITICAL - from juce8-critical-patterns.md pattern 11):**
```cpp
class NineONineEditor : public juce::AudioProcessorEditor {
private:
    // Order: Relays → WebView → Attachments
    std::vector<std::unique_ptr<juce::WebSliderRelay>> sliderRelays;     // 68 sliders
    std::vector<std::unique_ptr<juce::WebComboBoxRelay>> comboRelays;    // FXMode (int)
    std::unique_ptr<juce::WebBrowserComponent> webView;
    std::vector<std::unique_ptr<juce::WebSliderParameterAttachment>> attachments;
};
```

**WebSliderParameterAttachment signature (JUCE 8 - 3 parameters):**
```cpp
// JUCE 8 requires nullptr as 3rd parameter (undoManager)
attachment = std::make_unique<juce::WebSliderParameterAttachment>(
    *processor.parameters.getParameter("V0_Level"), *relay, nullptr);
```

**ES6 module loading (from juce8-critical-patterns.md pattern 21):**
```html
<script type="module" src="js/juce/index.js"></script>
<script type="module">
    import { getSliderState, getComboBoxState } from './js/juce/index.js';
    // FXMode uses getComboBoxState (it's an int parameter)
    // All continuous knobs use getSliderState
</script>
```

**valueChangedEvent callback (no parameters passed - from juce8-critical-patterns.md pattern 15):**
```javascript
// CORRECT: Read value inside callback
knobState.valueChangedEvent.addListener(() => {
    const value = knobState.getNormalisedValue();
    updateKnobVisual(value);
});
```

**Relative drag on knobs (from juce8-critical-patterns.md pattern 16):**
```javascript
let lastY = 0;
knob.addEventListener('mousedown', (e) => {
    isDragging = true;
    lastY = e.clientY;
});
document.addEventListener('mousemove', (e) => {
    if (!isDragging) return;
    const delta = lastY - e.clientY;
    rotation += delta * 0.5;
    rotation = Math.max(-135, Math.min(135, rotation));
    setKnobRotation(knob, rotation);
    lastY = e.clientY;
});
```

**FX mode button binding:**
```javascript
// FXMode is an AudioParameterInt (0-3)
// Use getComboBoxState OR getSliderState (int treated as slider 0.0-1.0 normalized)
// Recommended: Use 4 buttons that set the value directly via parameter
const fxModeState = getSliderState("FXMode");
modeButton.addEventListener('click', () => {
    // Set to normalized value: 0→0.0, 1→0.333, 2→0.667, 3→1.0
    fxModeState.setNormalisedValue(modeIndex / 3.0);
});
```

**Test Criteria:**
- [ ] All 11 voice knobs (Level, Pan, Tune, Attack, Decay) respond to drag
- [ ] Dragging voice knobs changes audio output in real-time
- [ ] FX mode buttons switch FX mode (audibly and visually)
- [ ] FX parameter knobs respond for active FX mode
- [ ] Host automation changes reflected in UI knobs
- [ ] Preset recall updates all UI controls to saved values
- [ ] MasterLevel and FXMix knobs work
- [ ] No frozen knobs, no undefined errors in console

---

### Phase 4.3: FX Panel and Visual Polish

**Goal:** FX mode-specific parameter panels, visual feedback, and aesthetic polish

**Components:**
- FX panel switching: Show/hide parameter panels based on active FXMode
- 4 FX panels (one per mode), only active panel visible
- FX mode button visual state (active/inactive button state)
- Daft Punk / industrial visual polish:
  - Mechanical knob appearance (metal-look dial with indicator line)
  - Dark background with subtle grid or texture
  - Drum voice labels with mechanical typography
  - FX section with mode indicator (LED-style active light)
- Optional: velocity activity indicators on voice panels (brief flash on trigger)
  - Use requestAnimationFrame loop for smooth fade (pattern 20)
  - C++ sends trigger event via native function call on note-on

**FX panel switching:**
```javascript
function updateFXPanel(modeIndex) {
    // Hide all 4 panels
    document.querySelectorAll('.fx-panel').forEach(p => p.style.display = 'none');
    // Show active panel
    document.querySelector(`.fx-panel[data-mode="${modeIndex}"]`).style.display = 'flex';
    // Update mode buttons
    document.querySelectorAll('.fx-mode-btn').forEach((btn, i) => {
        btn.classList.toggle('active', i === modeIndex);
    });
}
fxModeState.valueChangedEvent.addListener(() => {
    const mode = Math.round(fxModeState.getNormalisedValue() * 3);
    updateFXPanel(mode);
});
```

**Test Criteria:**
- [ ] Switching FX mode shows/hides correct parameter panel
- [ ] Active FX mode button is visually highlighted
- [ ] FX parameter knobs only visible for active mode
- [ ] Overall visual aesthetic matches Daft Punk / dark industrial theme
- [ ] Plugin renders correctly at final window size
- [ ] Knobs have correct visual range and center position indicators

---

## Implementation Flow

- Stage 0: Research and Planning - COMPLETE
- Stage 1: Foundation (CMakeLists, APVTS 70 params, MIDI routing, silent shell)
- Stage 2: DSP
  - Phase 3.1: Core voices (Kick, Snare, ClosedHat) - validate synthesis architecture
  - Phase 3.2: Full kit (remaining 8 voices + choke group)
  - Phase 3.3: FX module (all 4 modes + DryWetMixer)
- Stage 3: GUI
  - Phase 4.1: WebView layout (dark industrial theme, all sections visible)
  - Phase 4.2: Parameter binding (all 70 params, two-way communication)
  - Phase 4.3: FX panel switching + visual polish
- Stage 4: Validation (presets, pluginval, changelog)

---

## Implementation Notes

### Thread Safety

- All 70 parameter reads use `parameters.getRawParameterValue("ID")->load()` (atomic)
- Voice state (oscillator phases, envelope states) is audio-thread-only - UI never reads it
- No custom mutexes needed - APVTS handles all thread synchronization
- FX processor state (delay buffers, filter memory) is audio-thread-only

### Performance

**Estimated CPU at 48kHz, full 11-voice simultaneous playback + active FX:**
- Voices (all 11 active): ~25-35% single core
- FX active (chorus = most expensive): ~10-15%
- Total: ~40-50% single core (acceptable for studio instrument)

**Critical optimization: Voice IDLE skip**
```cpp
// In each voice process() function:
if (state.phase == VoicePhase::IDLE) return;  // Skip all computation
```
- In typical use, 8-9 voices are IDLE at any time
- This reduces CPU by ~70-80% in normal playing patterns

**Sine wave optimization:**
- Consider Taylor series approximation or lookup table for sin() in hot paths
- `std::sin()` is expensive (~20ns per call)
- Kick and snare are the highest-trigger-rate voices - optimize these first

### Latency

- Zero processing latency (no FFT, no lookahead)
- Report `getLatencySamples()` = 0
- JUNO Chorus has 6ms inherent BBD delay - considered a feature, not a defect
- Do NOT compensate chorus delay (it is the effect)

### Denormal Protection

```cpp
void processBlock(AudioBuffer<float>& buffer, MidiBuffer& midi) override
{
    juce::ScopedNoDenormals noDenormals;  // MUST be first line
    // ...
}
```
- Exponential decay envelopes approach 0 asymptotically - need denormal protection
- IIR filter internal state can also denormalize - ScopedNoDenormals covers this

### Known Challenges

1. **70-parameter APVTS wiring:** High probability of parameter ID typos. Use the `VOICE_NAMES[11]` array and programmatic ID generation to minimize manual string work.

2. **Voice-specific filter instances:** Each voice that uses IIR filters needs its OWN filter instance (IIR::Filter is stateful, shared instances would corrupt each other). 11 voices × up to 2 filters = up to 22 filter instances in PluginProcessor.

3. **Clap burst timing:** The clap implementation requires counting samples from trigger time. `state.elapsedSamples` must be an integer counter (not float) to avoid drift in burst timing.

4. **Hi-hat choke:** Must process choke BEFORE the ClosedHat trigger call in the MIDI processing loop, otherwise ClosedHat starts playing before OpenHat is stopped.

5. **FX mode switching clicks:** If user switches FXMode mid-sound, the outgoing FX state is abandoned mid-processing. Consider smoothing FXMode changes with a 5ms crossfade if clicking is audible.

6. **JUNO Chorus mono input:** The chorus BBD implementation sums L+R to mono before the delay lines. This is authentic (the JUNO-106 chorus is applied to the mono synth output). Stereo panning from the drum kit will be narrowed by the chorus effect - this is expected behavior.

7. **Large number of WebSliderRelays (68+):** Use vectors for relay and attachment storage. Initialize in constructor loop over VOICE_NAMES array. Building `.withOptionsFrom()` chain for 68+ relays requires passing all relays to WebBrowserComponent options.

8. **FXMode as integer parameter:** The APVTS `AudioParameterInt` for FXMode will appear as a normalized slider (0.0-1.0 mapped to 0-3). In the UI, use `Math.round(value * 3)` to get the integer mode. Consider using `AudioParameterChoice` instead for cleaner semantics - choice of {"8-Bit", "Tube", "Chorus", "Slap"} is more DAW-friendly.

### Voice Implementation Order (Recommended)

1. **Kick** - Simplest synthesis pattern (single sine + envelope), validates the core architecture
2. **Snare** - Adds noise + bandpass filter, validates IIR::Filter integration
3. **Closed Hat** - Validates 6-oscillator technique, validates HPF filter
4. **Open Hat** - Proves choke group mechanism
5. **Clap** - Validates multi-burst state machine
6. **Low Tom** - Reuses kick architecture (prove TomVoice class)
7. **Mid Tom** - Second instance of TomVoice
8. **Hi Tom** - Third instance of TomVoice
9. **Rim Shot** - Simple noise burst with bandpass
10. **Ride** - Proves ride-tuned 6-oscillator variant
11. **Crash** - Proves noise + oscillator hybrid

### FX Implementation Order (Recommended)

1. **Routing skeleton** - FXMode switch/if-else, DryWetMixer prepare/push/mix, prove FXMix works
2. **Tube Drive** - Simplest algorithm (tanh + IIR shelf), validates FX architecture
3. **Slap Delay** - Proves circular buffer delay line approach
4. **8-Bit Crusher** - Proves quantization + sample-hold algorithm
5. **JUNO Chorus** - Most complex (DelayLine + LFO), implement last

---

## References

- Creative brief: `plugins/NineONine/.ideas/creative-brief.md`
- Parameter spec: `plugins/NineONine/.ideas/parameter-spec-draft.md`
- DSP architecture: `plugins/NineONine/.ideas/architecture.md`

**Reference plugins for implementation patterns:**
- `Drum808` - Previous drum instrument implementation in this codebase (IS_SYNTH, MIDI routing, voice synthesis patterns)
- `OrganicHats` - Synthesized hi-hat implementation (oscillator-based cymbal synthesis)
- `VocalFlow` - Most recent plugin (current JUCE 8 patterns, WebView binding, multi-parameter management)
- `LushPad` - Synthesizer instrument with WebView UI (APVTS + WebView patterns)

**External references:**
- TR-909 Service Manual: polynominal.com/roland-tr909/roland-tr909-service-manual.pdf
- Hi-hat synthesis: joesul.li/van/synthesizing-hi-hats/
- JUNO chorus analysis: florian-anwander.de/roland_string_choruses/
- Percussion synthesis textbook: cim.mcgill.ca/~clark/nordmodularbook/nm_percussion.html
