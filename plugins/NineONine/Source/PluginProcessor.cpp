#include "PluginProcessor.h"
#include "PluginEditor.h"

//==============================================================================
// MIDI note to voice index lookup table (GM drum map)
// -1 = unassigned, 0-10 = voice index
//==============================================================================
const int NineONineAudioProcessor::NOTE_TO_VOICE[128] =
{
    -1, -1, -1, -1, -1, -1, -1, -1,  //   0-7
    -1, -1, -1, -1, -1, -1, -1, -1,  //   8-15
    -1, -1, -1, -1, -1, -1, -1, -1,  //  16-23
    -1, -1, -1, -1, -1, -1, -1, -1,  //  24-31
    -1, -1, -1, -1,                   //  32-35
     0,                               //  36 = Kick        (C1)
     2,                               //  37 = RimShot      (C#1)
     1,                               //  38 = Snare        (D1)
     3,                               //  39 = Clap         (D#1)
    -1,                               //  40
    -1,                               //  41
     7,                               //  42 = ClosedHat    (F#1)
    -1,                               //  43
    -1,                               //  44
     4,                               //  45 = LowTom       (A1)
     8,                               //  46 = OpenHat      (A#1)
     5,                               //  47 = MidTom       (B1)
    -1,                               //  48
    10,                               //  49 = Crash        (C#2)
     6,                               //  50 = HiTom        (D2)
     9,                               //  51 = Ride         (D#2)
    -1, -1, -1, -1, -1, -1, -1, -1,  //  52-59
    -1, -1, -1, -1, -1, -1, -1, -1,  //  60-67
    -1, -1, -1, -1, -1, -1, -1, -1,  //  68-75
    -1, -1, -1, -1, -1, -1, -1, -1,  //  76-83
    -1, -1, -1, -1, -1, -1, -1, -1,  //  84-91
    -1, -1, -1, -1, -1, -1, -1, -1,  //  92-99
    -1, -1, -1, -1, -1, -1, -1, -1,  // 100-107
    -1, -1, -1, -1, -1, -1, -1, -1,  // 108-115
    -1, -1, -1, -1, -1, -1, -1, -1,  // 116-123
    -1, -1, -1, -1                    // 124-127
};

//==============================================================================
// Parameter Layout
//==============================================================================
juce::AudioProcessorValueTreeState::ParameterLayout NineONineAudioProcessor::createParameterLayout()
{
    juce::AudioProcessorValueTreeState::ParameterLayout layout;

    //--------------------------------------------------------------------------
    // Global Parameters (3)
    //--------------------------------------------------------------------------

    // MasterLevel - Float, 0.0-1.0, default 0.8
    layout.add(std::make_unique<juce::AudioParameterFloat>(
        juce::ParameterID { "MasterLevel", 1 },
        "Master Level",
        juce::NormalisableRange<float>(0.0f, 1.0f, 0.001f),
        0.8f,
        ""
    ));

    // FXMode - Choice, 4 modes, default 0 (8-Bit)
    layout.add(std::make_unique<juce::AudioParameterChoice>(
        juce::ParameterID { "FXMode", 1 },
        "FX Mode",
        juce::StringArray { "8-Bit", "Tube", "Chorus", "Slap" },
        0
    ));

    // FXMix - Float, 0.0-1.0, default 0.5
    layout.add(std::make_unique<juce::AudioParameterFloat>(
        juce::ParameterID { "FXMix", 1 },
        "FX Mix",
        juce::NormalisableRange<float>(0.0f, 1.0f, 0.001f),
        0.5f,
        ""
    ));

    //--------------------------------------------------------------------------
    // Per-Voice Parameters (55 = 11 voices x 5 params)
    // Voice order: Kick=0, Snare=1, RimShot=2, Clap=3, LowTom=4, MidTom=5,
    //              HiTom=6, ClosedHat=7, OpenHat=8, Ride=9, Crash=10
    //--------------------------------------------------------------------------

    // Per-voice default Decay values (seconds)
    static const float VOICE_DECAY_DEFAULTS[11] = {
        0.5f,   // 0: Kick
        0.2f,   // 1: Snare
        0.1f,   // 2: RimShot
        0.15f,  // 3: Clap
        0.4f,   // 4: LowTom
        0.3f,   // 5: MidTom
        0.25f,  // 6: HiTom
        0.05f,  // 7: ClosedHat
        0.4f,   // 8: OpenHat
        0.8f,   // 9: Ride
        1.2f    // 10: Crash
    };

    for (int v = 0; v < 11; ++v)
    {
        juce::String prefix = "V" + juce::String(v) + "_";

        // Level - Float, 0.0-1.0, default 0.75
        layout.add(std::make_unique<juce::AudioParameterFloat>(
            juce::ParameterID { prefix + "Level", 1 },
            prefix + "Level",
            juce::NormalisableRange<float>(0.0f, 1.0f, 0.001f),
            0.75f,
            ""
        ));

        // Pan - Float, -1.0 to 1.0, default 0.0
        layout.add(std::make_unique<juce::AudioParameterFloat>(
            juce::ParameterID { prefix + "Pan", 1 },
            prefix + "Pan",
            juce::NormalisableRange<float>(-1.0f, 1.0f, 0.001f),
            0.0f,
            ""
        ));

        // Tune - Float, -12.0 to 12.0 semitones, default 0.0
        layout.add(std::make_unique<juce::AudioParameterFloat>(
            juce::ParameterID { prefix + "Tune", 1 },
            prefix + "Tune",
            juce::NormalisableRange<float>(-12.0f, 12.0f, 0.01f),
            0.0f,
            "st"
        ));

        // Attack - Float, 0.001-0.1 seconds, default 0.005
        layout.add(std::make_unique<juce::AudioParameterFloat>(
            juce::ParameterID { prefix + "Attack", 1 },
            prefix + "Attack",
            juce::NormalisableRange<float>(0.001f, 0.1f, 0.001f, 0.5f),
            0.005f,
            "s"
        ));

        // Decay - Float, 0.05-2.0 seconds, voice-specific default
        layout.add(std::make_unique<juce::AudioParameterFloat>(
            juce::ParameterID { prefix + "Decay", 1 },
            prefix + "Decay",
            juce::NormalisableRange<float>(0.05f, 2.0f, 0.001f, 0.5f),
            VOICE_DECAY_DEFAULTS[v],
            "s"
        ));
    }

    //--------------------------------------------------------------------------
    // FX Parameters (12 = 3 per mode x 4 modes)
    //--------------------------------------------------------------------------

    // 8-Bit Mode
    // FX8_BitDepth - Choice (4-16 bit depths), default index 4 (= 8-bit)
    layout.add(std::make_unique<juce::AudioParameterChoice>(
        juce::ParameterID { "FX8_BitDepth", 1 },
        "Bit Depth",
        juce::StringArray { "4", "5", "6", "7", "8", "9", "10", "11", "12", "13", "14", "15", "16" },
        4  // Default index 4 = "8" (8-bit depth)
    ));

    // FX8_SRReduce - Float, 1.0-16.0, default 4.0
    layout.add(std::make_unique<juce::AudioParameterFloat>(
        juce::ParameterID { "FX8_SRReduce", 1 },
        "SR Reduce",
        juce::NormalisableRange<float>(1.0f, 16.0f, 0.01f),
        4.0f,
        "x"
    ));

    // FX8_Drive - Float, 0.0-1.0, default 0.3
    layout.add(std::make_unique<juce::AudioParameterFloat>(
        juce::ParameterID { "FX8_Drive", 1 },
        "8-Bit Drive",
        juce::NormalisableRange<float>(0.0f, 1.0f, 0.001f),
        0.3f,
        ""
    ));

    // Tube Drive Mode
    // FXTube_Drive - Float, 0.0-1.0, default 0.4
    layout.add(std::make_unique<juce::AudioParameterFloat>(
        juce::ParameterID { "FXTube_Drive", 1 },
        "Tube Drive",
        juce::NormalisableRange<float>(0.0f, 1.0f, 0.001f),
        0.4f,
        ""
    ));

    // FXTube_Tone - Float, 0.0-1.0, default 0.5
    layout.add(std::make_unique<juce::AudioParameterFloat>(
        juce::ParameterID { "FXTube_Tone", 1 },
        "Tube Tone",
        juce::NormalisableRange<float>(0.0f, 1.0f, 0.001f),
        0.5f,
        ""
    ));

    // FXTube_Bias - Float, 0.0-1.0, default 0.5
    layout.add(std::make_unique<juce::AudioParameterFloat>(
        juce::ParameterID { "FXTube_Bias", 1 },
        "Tube Bias",
        juce::NormalisableRange<float>(0.0f, 1.0f, 0.001f),
        0.5f,
        ""
    ));

    // JUNO Chorus Mode
    // FXChorus_Rate - Float, 0.1-5.0 Hz, default 0.8
    layout.add(std::make_unique<juce::AudioParameterFloat>(
        juce::ParameterID { "FXChorus_Rate", 1 },
        "Chorus Rate",
        juce::NormalisableRange<float>(0.1f, 5.0f, 0.01f),
        0.8f,
        "Hz"
    ));

    // FXChorus_Depth - Float, 0.0-1.0, default 0.5
    layout.add(std::make_unique<juce::AudioParameterFloat>(
        juce::ParameterID { "FXChorus_Depth", 1 },
        "Chorus Depth",
        juce::NormalisableRange<float>(0.0f, 1.0f, 0.001f),
        0.5f,
        ""
    ));

    // FXChorus_Mode - Choice, 0=JUNO-I, 1=JUNO-II, default 0
    layout.add(std::make_unique<juce::AudioParameterChoice>(
        juce::ParameterID { "FXChorus_Mode", 1 },
        "Chorus Mode",
        juce::StringArray { "JUNO-I", "JUNO-II" },
        0
    ));

    // Slap Delay Mode
    // FXSlap_Time - Float, 0.03-0.25 seconds, default 0.08
    layout.add(std::make_unique<juce::AudioParameterFloat>(
        juce::ParameterID { "FXSlap_Time", 1 },
        "Slap Time",
        juce::NormalisableRange<float>(0.03f, 0.25f, 0.001f),
        0.08f,
        "s"
    ));

    // FXSlap_Feedback - Float, 0.0-0.7, default 0.2
    layout.add(std::make_unique<juce::AudioParameterFloat>(
        juce::ParameterID { "FXSlap_Feedback", 1 },
        "Slap Feedback",
        juce::NormalisableRange<float>(0.0f, 0.7f, 0.001f),
        0.2f,
        ""
    ));

    // FXSlap_Tone - Float, 0.0-1.0, default 0.6
    layout.add(std::make_unique<juce::AudioParameterFloat>(
        juce::ParameterID { "FXSlap_Tone", 1 },
        "Slap Tone",
        juce::NormalisableRange<float>(0.0f, 1.0f, 0.001f),
        0.6f,
        ""
    ));

    return layout;
}

//==============================================================================
// Constructor / Destructor
//==============================================================================
NineONineAudioProcessor::NineONineAudioProcessor()
    // Instrument plugin - output-only bus (no input bus, per Pattern 4)
    : AudioProcessor(BusesProperties()
                        .withOutput("Output", juce::AudioChannelSet::stereo(), true))
    , parameters(*this, nullptr, "NineONineState", createParameterLayout())
{
}

NineONineAudioProcessor::~NineONineAudioProcessor()
{
}

//==============================================================================
// Audio Lifecycle
//==============================================================================
void NineONineAudioProcessor::prepareToPlay(double sampleRate, int samplesPerBlock)
{
    currentSampleRate = sampleRate;
    currentBlockSize = samplesPerBlock;

    // Prepare DSP filter spec (mono - filters process one channel at a time)
    juce::dsp::ProcessSpec filterSpec;
    filterSpec.sampleRate        = sampleRate;
    filterSpec.maximumBlockSize  = static_cast<juce::uint32>(samplesPerBlock);
    filterSpec.numChannels       = 1;

    // Snare bandpass filter: 1.5kHz, Q=2.0
    snareNoiseFilter.prepare(filterSpec);
    snareNoiseFilter.coefficients = juce::dsp::IIR::Coefficients<float>::makeBandPass(
        sampleRate, 1500.0f, 2.0f);
    snareNoiseFilter.reset();

    // ClosedHat highpass filter: 7kHz, Q=0.707 (Butterworth)
    closedHatFilter.prepare(filterSpec);
    closedHatFilter.coefficients = juce::dsp::IIR::Coefficients<float>::makeHighPass(
        sampleRate, 7000.0f, 0.707f);
    closedHatFilter.reset();

    // Phase 3.2 filter initialization

    // RimShot bandpass: 1.2kHz, Q=4.0 (tight bandpass for "crack" character)
    rimShotFilter.prepare(filterSpec);
    rimShotFilter.coefficients = juce::dsp::IIR::Coefficients<float>::makeBandPass(
        sampleRate, 1200.0f, 4.0f);
    rimShotFilter.reset();

    // Clap bandpass: 1.2kHz, Q=2.0 - 4 instances for sequential noise bursts
    for (auto& f : clapFilter)
    {
        f.prepare(filterSpec);
        f.coefficients = juce::dsp::IIR::Coefficients<float>::makeBandPass(
            sampleRate, 1200.0f, 2.0f);
        f.reset();
    }

    // OpenHat highpass: 7kHz, Q=0.707 (same cutoff as ClosedHat, longer decay)
    openHatFilter.prepare(filterSpec);
    openHatFilter.coefficients = juce::dsp::IIR::Coefficients<float>::makeHighPass(
        sampleRate, 7000.0f, 0.707f);
    openHatFilter.reset();

    // Ride HPF: 5kHz for base metallic content
    rideHpFilter.prepare(filterSpec);
    rideHpFilter.coefficients = juce::dsp::IIR::Coefficients<float>::makeHighPass(
        sampleRate, 5000.0f, 0.707f);
    rideHpFilter.reset();

    // Ride BPF: 9kHz for "ping" resonance
    rideBpFilter.prepare(filterSpec);
    rideBpFilter.coefficients = juce::dsp::IIR::Coefficients<float>::makeBandPass(
        sampleRate, 9000.0f, 2.0f);
    rideBpFilter.reset();

    // Crash HPF: 4kHz for cymbal wash
    crashHpFilter.prepare(filterSpec);
    crashHpFilter.coefficients = juce::dsp::IIR::Coefficients<float>::makeHighPass(
        sampleRate, 4000.0f, 0.707f);
    crashHpFilter.reset();

    // Crash BPF: 8kHz for shimmer
    crashBpFilter.prepare(filterSpec);
    crashBpFilter.coefficients = juce::dsp::IIR::Coefficients<float>::makeBandPass(
        sampleRate, 8000.0f, 2.0f);
    crashBpFilter.reset();

    // Reset all voices to IDLE state
    for (auto& voice : voices)
    {
        voice.phase          = VoiceState::Phase::IDLE;
        voice.envGain        = 0.0f;
        voice.velocity       = 0.0f;
        voice.elapsedSamples = 0.0;
        for (auto& p : voice.oscPhase) p = 0.0f;
        voice.oscPhase2 = 0.0f;
    }

    // -----------------------------------------------------------------------
    // Phase 3.3: FX Module preparation
    // -----------------------------------------------------------------------

    // DryWetMixer (stereo spec)
    juce::dsp::ProcessSpec stereoSpec;
    stereoSpec.sampleRate       = sampleRate;
    stereoSpec.maximumBlockSize = static_cast<juce::uint32>(samplesPerBlock);
    stereoSpec.numChannels      = 2;

    dryWetMixer.prepare(stereoSpec);
    dryWetMixer.reset();

    // Tube Drive tone filters (mono spec = filterSpec)
    tubeToneFilterL.prepare(filterSpec);
    tubeToneFilterR.prepare(filterSpec);
    auto tubeToneCoeffs = juce::dsp::IIR::Coefficients<float>::makeHighShelf(
        sampleRate, 4000.0f, 0.707f, 1.0f);
    tubeToneFilterL.coefficients = tubeToneCoeffs;
    tubeToneFilterR.coefficients = tubeToneCoeffs;
    tubeToneFilterL.reset();
    tubeToneFilterR.reset();

    // JUNO Chorus delay lines
    chorusDelayL.prepare(filterSpec);
    chorusDelayL.setMaximumDelayInSamples(8192);
    chorusDelayL.reset();
    chorusDelayR.prepare(filterSpec);
    chorusDelayR.setMaximumDelayInSamples(8192);
    chorusDelayR.reset();
    chorusLfoPhase = 0.0f;

    // Slap Delay
    int slapMaxSamples = static_cast<int>(0.26 * sampleRate) + 1;
    slapDelayL.prepare(filterSpec);
    slapDelayL.setMaximumDelayInSamples(slapMaxSamples);
    slapDelayL.reset();
    slapDelayR.prepare(filterSpec);
    slapDelayR.setMaximumDelayInSamples(slapMaxSamples);
    slapDelayR.reset();
    slapFeedbackL = 0.0f;
    slapFeedbackR = 0.0f;

    slapToneFilterL.prepare(filterSpec);
    slapToneFilterR.prepare(filterSpec);
    auto slapToneCoeffs = juce::dsp::IIR::Coefficients<float>::makeLowPass(
        sampleRate, 4000.0f, 0.707f);
    slapToneFilterL.coefficients = slapToneCoeffs;
    slapToneFilterR.coefficients = slapToneCoeffs;
    slapToneFilterL.reset();
    slapToneFilterR.reset();

    // Reset bit crusher state
    bitCrusherHoldCounter         = 0;
    bitCrusherLastValue[0]        = 0.0f;
    bitCrusherLastValue[1]        = 0.0f;
}

void NineONineAudioProcessor::releaseResources()
{
    // Filters are stack-allocated members - nothing to explicitly release
    // Voice states are reset in prepareToPlay on next use
}

//==============================================================================
// processBlock - Stage 2 Phase 3.2: Full 11-voice kit synthesis
//==============================================================================
void NineONineAudioProcessor::processBlock(juce::AudioBuffer<float>& buffer, juce::MidiBuffer& midiMessages)
{
    juce::ScopedNoDenormals noDenormals;

    // Ensure stereo output is available
    auto* dataL = buffer.getWritePointer(0);
    auto* dataR = (buffer.getNumChannels() > 1) ? buffer.getWritePointer(1) : dataL;

    // Clear output buffer
    buffer.clear();

    // -----------------------------------------------------------------------
    // 1. Process MIDI messages
    // -----------------------------------------------------------------------
    for (const auto metadata : midiMessages)
    {
        auto msg = metadata.getMessage();

        if (msg.isNoteOn())
        {
            int note      = msg.getNoteNumber();
            float velocity = msg.getVelocity() / 127.0f;

            if (note >= 0 && note < 128 && NOTE_TO_VOICE[note] >= 0)
            {
                int voiceIdx = NOTE_TO_VOICE[note];

                // Choke group: Closed hat chokes open hat
                if (voiceIdx == VOICE_CLOSED_HAT)
                    voices[VOICE_OPEN_HAT].triggerChoke();

                voices[voiceIdx].trigger(velocity);
            }
        }
        // Note-off ignored - drums are one-shot
    }

    // -----------------------------------------------------------------------
    // 2. Read per-voice parameters once per block (real-time safe, not per-sample)
    // -----------------------------------------------------------------------
    const float sampleRate = static_cast<float>(currentSampleRate);

    // Kick (Voice 0) parameters
    const float kickLevel   = parameters.getRawParameterValue("V0_Level")->load();
    const float kickPan     = parameters.getRawParameterValue("V0_Pan")->load();
    const float kickTune    = parameters.getRawParameterValue("V0_Tune")->load();
    const float kickAttack  = parameters.getRawParameterValue("V0_Attack")->load();
    const float kickDecay   = parameters.getRawParameterValue("V0_Decay")->load();

    // Snare (Voice 1) parameters
    const float snareLevel  = parameters.getRawParameterValue("V1_Level")->load();
    const float snarePan    = parameters.getRawParameterValue("V1_Pan")->load();
    const float snareTune   = parameters.getRawParameterValue("V1_Tune")->load();
    const float snareAttack = parameters.getRawParameterValue("V1_Attack")->load();
    const float snareDecay  = parameters.getRawParameterValue("V1_Decay")->load();

    // ClosedHat (Voice 7) parameters
    const float hatLevel    = parameters.getRawParameterValue("V7_Level")->load();
    const float hatPan      = parameters.getRawParameterValue("V7_Pan")->load();
    const float hatTune     = parameters.getRawParameterValue("V7_Tune")->load();
    const float hatAttack   = parameters.getRawParameterValue("V7_Attack")->load();
    const float hatDecay    = parameters.getRawParameterValue("V7_Decay")->load();

    // OpenHat (Voice 8) parameters
    const float openHatLevel  = parameters.getRawParameterValue("V8_Level")->load();
    const float openHatPan    = parameters.getRawParameterValue("V8_Pan")->load();
    const float openHatTune   = parameters.getRawParameterValue("V8_Tune")->load();
    const float openHatAttack = parameters.getRawParameterValue("V8_Attack")->load();
    const float openHatDecay  = parameters.getRawParameterValue("V8_Decay")->load();

    // RimShot (Voice 2) parameters
    const float rimLevel  = parameters.getRawParameterValue("V2_Level")->load();
    const float rimPan    = parameters.getRawParameterValue("V2_Pan")->load();
    const float rimTune   = parameters.getRawParameterValue("V2_Tune")->load();
    const float rimAttack = parameters.getRawParameterValue("V2_Attack")->load();
    const float rimDecay  = parameters.getRawParameterValue("V2_Decay")->load();

    // Clap (Voice 3) parameters
    const float clapLevel  = parameters.getRawParameterValue("V3_Level")->load();
    const float clapPan    = parameters.getRawParameterValue("V3_Pan")->load();
    // V3_Tune unused for clap (noise-based, no pitch)
    const float clapAttack = parameters.getRawParameterValue("V3_Attack")->load();
    const float clapDecay  = parameters.getRawParameterValue("V3_Decay")->load();

    // LowTom (Voice 4) parameters
    const float lowTomLevel  = parameters.getRawParameterValue("V4_Level")->load();
    const float lowTomPan    = parameters.getRawParameterValue("V4_Pan")->load();
    const float lowTomTune   = parameters.getRawParameterValue("V4_Tune")->load();
    const float lowTomAttack = parameters.getRawParameterValue("V4_Attack")->load();
    const float lowTomDecay  = parameters.getRawParameterValue("V4_Decay")->load();

    // MidTom (Voice 5) parameters
    const float midTomLevel  = parameters.getRawParameterValue("V5_Level")->load();
    const float midTomPan    = parameters.getRawParameterValue("V5_Pan")->load();
    const float midTomTune   = parameters.getRawParameterValue("V5_Tune")->load();
    const float midTomAttack = parameters.getRawParameterValue("V5_Attack")->load();
    const float midTomDecay  = parameters.getRawParameterValue("V5_Decay")->load();

    // HiTom (Voice 6) parameters
    const float hiTomLevel  = parameters.getRawParameterValue("V6_Level")->load();
    const float hiTomPan    = parameters.getRawParameterValue("V6_Pan")->load();
    const float hiTomTune   = parameters.getRawParameterValue("V6_Tune")->load();
    const float hiTomAttack = parameters.getRawParameterValue("V6_Attack")->load();
    const float hiTomDecay  = parameters.getRawParameterValue("V6_Decay")->load();

    // Ride (Voice 9) parameters
    const float rideLevel  = parameters.getRawParameterValue("V9_Level")->load();
    const float ridePan    = parameters.getRawParameterValue("V9_Pan")->load();
    const float rideTune   = parameters.getRawParameterValue("V9_Tune")->load();
    const float rideAttack = parameters.getRawParameterValue("V9_Attack")->load();
    const float rideDecay  = parameters.getRawParameterValue("V9_Decay")->load();

    // Crash (Voice 10) parameters
    const float crashLevel  = parameters.getRawParameterValue("V10_Level")->load();
    const float crashPan    = parameters.getRawParameterValue("V10_Pan")->load();
    const float crashTune   = parameters.getRawParameterValue("V10_Tune")->load();
    const float crashAttack = parameters.getRawParameterValue("V10_Attack")->load();
    const float crashDecay  = parameters.getRawParameterValue("V10_Decay")->load();

    // Master level
    const float masterLevel = parameters.getRawParameterValue("MasterLevel")->load();

    // Pre-compute tune multipliers (semitones to frequency ratio)
    const float kickTuneMultiplier    = std::pow(2.0f, kickTune    / 12.0f);
    const float snareTuneMultiplier   = std::pow(2.0f, snareTune   / 12.0f);
    const float hatTuneMultiplier     = std::pow(2.0f, hatTune     / 12.0f);
    const float openHatTuneMultiplier = std::pow(2.0f, openHatTune / 12.0f);
    const float rimTuneMultiplier     = std::pow(2.0f, rimTune     / 12.0f);
    const float lowTomTuneMultiplier  = std::pow(2.0f, lowTomTune  / 12.0f);
    const float midTomTuneMultiplier  = std::pow(2.0f, midTomTune  / 12.0f);
    const float hiTomTuneMultiplier   = std::pow(2.0f, hiTomTune   / 12.0f);
    const float rideTuneMultiplier    = std::pow(2.0f, rideTune    / 12.0f);
    const float crashTuneMultiplier   = std::pow(2.0f, crashTune   / 12.0f);

    // Pre-compute equal-power pan gains
    // panVal in [-1,+1] -> angle in [0, pi/2]
    auto computePan = [](float panVal, float& panL, float& panR)
    {
        float angle = (panVal + 1.0f) * juce::MathConstants<float>::pi / 4.0f;
        panL = std::cos(angle);
        panR = std::sin(angle);
    };

    float kickPanL,    kickPanR;
    float snarePanL,   snarePanR;
    float hatPanL,     hatPanR;
    float openHatPanL, openHatPanR;
    float rimPanL,     rimPanR;
    float clapPanL,    clapPanR;
    float lowTomPanL,  lowTomPanR;
    float midTomPanL,  midTomPanR;
    float hiTomPanL,   hiTomPanR;
    float ridePanL,    ridePanR;
    float crashPanL,   crashPanR;
    computePan(kickPan,    kickPanL,    kickPanR);
    computePan(snarePan,   snarePanL,   snarePanR);
    computePan(hatPan,     hatPanL,     hatPanR);
    computePan(openHatPan, openHatPanL, openHatPanR);
    computePan(rimPan,     rimPanL,     rimPanR);
    computePan(clapPan,    clapPanL,    clapPanR);
    computePan(lowTomPan,  lowTomPanL,  lowTomPanR);
    computePan(midTomPan,  midTomPanL,  midTomPanR);
    computePan(hiTomPan,   hiTomPanL,   hiTomPanR);
    computePan(ridePan,    ridePanL,    ridePanR);
    computePan(crashPan,   crashPanL,   crashPanR);

    // Static hi-hat frequency ratios (inharmonic - creates metallic character)
    static const float HAT_RATIOS[6] = { 1.0f, 1.342f, 1.667f, 2.000f, 2.267f, 2.756f };

    // -----------------------------------------------------------------------
    // 3. Per-sample synthesis loop
    // -----------------------------------------------------------------------
    const int numSamples = buffer.getNumSamples();

    for (int i = 0; i < numSamples; ++i)
    {
        float accumL = 0.0f;
        float accumR = 0.0f;

        // -------------------------------------------------------------------
        // KICK (Voice 0)
        // -------------------------------------------------------------------
        if (voices[VOICE_KICK].isActive())
        {
            VoiceState& v = voices[VOICE_KICK];
            double t = v.elapsedSamples / static_cast<double>(sampleRate);

            // Amplitude envelope: linear attack, exponential decay
            float amp = 0.0f;
            if (t < static_cast<double>(kickAttack))
            {
                amp = static_cast<float>(t / kickAttack);
            }
            else
            {
                float tDecay = static_cast<float>(t - kickAttack);
                amp = std::exp(-tDecay * (6.908f / kickDecay));
            }

            if (amp < 0.0001f)
            {
                v.phase = VoiceState::Phase::IDLE;
                amp = 0.0f;
            }

            if (v.isActive())
            {
                // Pitch sweep: exponential decay from startFreq to endFreq
                float startFreq = 160.0f * kickTuneMultiplier;
                float endFreq   = 50.0f  * kickTuneMultiplier;
                float freq = endFreq + (startFreq - endFreq) * std::exp(-(float)t * 40.0f);

                // Advance oscillator phase (normalized 0..1)
                v.oscPhase[0] += freq / sampleRate;
                if (v.oscPhase[0] >= 1.0f) v.oscPhase[0] -= 1.0f;

                // Sine oscillator output
                float sineOut = std::sin(v.oscPhase[0] * juce::MathConstants<float>::twoPi);

                // Click transient: short white noise burst at attack
                float click = 0.0f;
                if (t < 0.005)
                {
                    click = (noise.nextFloat() * 2.0f - 1.0f);
                    click *= std::exp(-(float)t * 600.0f) * 0.4f;
                }

                float out = (sineOut + click) * amp * v.velocity * kickLevel;

                accumL += out * kickPanL;
                accumR += out * kickPanR;
            }
        }

        // -------------------------------------------------------------------
        // SNARE (Voice 1)
        // -------------------------------------------------------------------
        if (voices[VOICE_SNARE].isActive())
        {
            VoiceState& v = voices[VOICE_SNARE];
            double t = v.elapsedSamples / static_cast<double>(sampleRate);

            // Amplitude envelope (governs attack phase)
            float amp = 0.0f;
            if (t < static_cast<double>(snareAttack))
            {
                amp = static_cast<float>(t / snareAttack);
            }
            else
            {
                float tDecay = static_cast<float>(t - snareAttack);
                amp = std::exp(-tDecay * (6.908f / snareDecay));
            }

            if (amp < 0.0001f)
            {
                v.phase = VoiceState::Phase::IDLE;
                amp = 0.0f;
            }

            if (v.isActive())
            {
                // Tone layer: sine with slight pitch drop
                float toneFreq    = 185.0f * snareTuneMultiplier;
                float toneFreqNow = toneFreq * std::exp(-(float)t * 8.0f);

                v.oscPhase2 += toneFreqNow / sampleRate;
                if (v.oscPhase2 >= 1.0f) v.oscPhase2 -= 1.0f;

                float toneOut = std::sin(v.oscPhase2 * juce::MathConstants<float>::twoPi);
                float toneAmp = std::exp(-(float)t * (6.908f / (snareDecay * 0.6f)));

                // Noise layer: white noise through bandpass filter
                float noiseIn  = noise.nextFloat() * 2.0f - 1.0f;
                float noiseOut = snareNoiseFilter.processSample(noiseIn);
                float noiseAmp = std::exp(-(float)t * (6.908f / snareDecay));

                // Combine 50% tone + 50% noise, apply attack envelope
                float out = (toneOut * toneAmp * 0.5f + noiseOut * noiseAmp * 0.5f)
                            * amp * v.velocity * snareLevel;

                accumL += out * snarePanL;
                accumR += out * snarePanR;
            }
        }

        // -------------------------------------------------------------------
        // CLOSED HAT (Voice 7)
        // -------------------------------------------------------------------
        if (voices[VOICE_CLOSED_HAT].isActive())
        {
            VoiceState& v = voices[VOICE_CLOSED_HAT];
            double t = v.elapsedSamples / static_cast<double>(sampleRate);

            // Amplitude envelope
            float amp = 0.0f;
            if (t < static_cast<double>(hatAttack))
            {
                amp = static_cast<float>(t / hatAttack);
            }
            else
            {
                float tDecay = static_cast<float>(t - hatAttack);
                amp = std::exp(-tDecay * (6.908f / hatDecay));
            }

            if (amp < 0.0001f)
            {
                v.phase = VoiceState::Phase::IDLE;
                amp = 0.0f;
            }

            if (v.isActive())
            {
                float baseFreq = 400.0f * hatTuneMultiplier;
                float sumOsc   = 0.0f;

                for (int o = 0; o < 6; ++o)
                {
                    float freq = baseFreq * HAT_RATIOS[o];
                    v.oscPhase[o] += freq / sampleRate;
                    if (v.oscPhase[o] >= 1.0f) v.oscPhase[o] -= 1.0f;

                    // Square wave: +1 if phase < 0.5, else -1
                    sumOsc += (v.oscPhase[o] < 0.5f) ? 1.0f : -1.0f;
                }
                sumOsc /= 6.0f; // normalize

                // Highpass filter for metallic character
                float filtered = closedHatFilter.processSample(sumOsc);

                float out = filtered * amp * v.velocity * hatLevel;

                accumL += out * hatPanL;
                accumR += out * hatPanR;
            }
        }

        // -------------------------------------------------------------------
        // RIMSHOT (Voice 2)
        // -------------------------------------------------------------------
        if (voices[VOICE_RIMSHOT].isActive())
        {
            VoiceState& v = voices[VOICE_RIMSHOT];
            double t = v.elapsedSamples / static_cast<double>(sampleRate);

            float amp = 0.0f;
            if (t < static_cast<double>(rimAttack))
            {
                amp = static_cast<float>(t / rimAttack);
            }
            else
            {
                float tDecay = static_cast<float>(t - rimAttack);
                amp = std::exp(-tDecay * (6.908f / rimDecay));
            }

            if (amp < 0.0001f)
            {
                v.phase = VoiceState::Phase::IDLE;
                amp = 0.0f;
            }

            if (v.isActive())
            {
                // Noise burst through tight bandpass for "stick on rim" character
                float noiseIn  = noise.nextFloat() * 2.0f - 1.0f;
                float noiseOut = rimShotFilter.processSample(noiseIn);

                // Short sine crack at ~800Hz for initial attack transient
                float crackFreq = 800.0f * rimTuneMultiplier;
                v.oscPhase2 += crackFreq / sampleRate;
                if (v.oscPhase2 >= 1.0f) v.oscPhase2 -= 1.0f;
                float crackSine = std::sin(v.oscPhase2 * juce::MathConstants<float>::twoPi);
                float crackAmp  = (t < 0.015) ? std::exp(-(float)t * 200.0f) : 0.0f;

                float out = (noiseOut * 0.7f + crackSine * crackAmp * 0.3f)
                            * amp * v.velocity * rimLevel;

                accumL += out * rimPanL;
                accumR += out * rimPanR;
            }
        }

        // -------------------------------------------------------------------
        // CLAP (Voice 3) - 4 sequential noise bursts (0/6/12/18ms offsets)
        // -------------------------------------------------------------------
        if (voices[VOICE_CLAP].isActive())
        {
            VoiceState& v = voices[VOICE_CLAP];

            // Compute per-burst output: bursts at fixed offsets, last uses V3_Decay
            const double burstOffsetSamples[4] = {
                0.0,
                0.006 * static_cast<double>(sampleRate),
                0.012 * static_cast<double>(sampleRate),
                0.018 * static_cast<double>(sampleRate)
            };

            // Attack envelope for clap onset (clapAttack controls initial swell)
            double tTotal = v.elapsedSamples / static_cast<double>(sampleRate);
            float masterAmp = 0.0f;
            if (tTotal < static_cast<double>(clapAttack))
            {
                masterAmp = static_cast<float>(tTotal / clapAttack);
            }
            else
            {
                masterAmp = 1.0f;  // Burst timing handles per-burst decay
            }

            // Deactivate once the last burst has fully decayed
            // Last burst starts at 18ms; check if it's expired
            double lastBurstElapsed = v.elapsedSamples - burstOffsetSamples[3];
            if (lastBurstElapsed > 0.0)
            {
                double lastBurstT = lastBurstElapsed / static_cast<double>(sampleRate);
                float lastAmp = std::exp(-(float)lastBurstT * (6.908f / clapDecay));
                if (lastAmp < 0.0001f)
                    v.phase = VoiceState::Phase::IDLE;
            }

            if (v.isActive())
            {
                float clapOut = 0.0f;
                for (int b = 0; b < 4; ++b)
                {
                    double elapsed = v.elapsedSamples - burstOffsetSamples[b];
                    if (elapsed < 0.0)
                        continue;  // This burst hasn't started yet

                    double burstT = elapsed / static_cast<double>(sampleRate);
                    // First 3 bursts: short 15ms decay; last burst: user-controlled decay
                    float burstDecayTime = (b < 3) ? 0.015f : clapDecay;
                    float burstAmp = std::exp(-(float)burstT * (6.908f / burstDecayTime));

                    float noiseIn  = noise.nextFloat() * 2.0f - 1.0f;
                    float filtered = clapFilter[b].processSample(noiseIn);
                    clapOut += filtered * burstAmp;
                }

                float out = clapOut * masterAmp * v.velocity * clapLevel;
                accumL += out * clapPanL;
                accumR += out * clapPanR;
            }
        }

        // -------------------------------------------------------------------
        // LOW TOM (Voice 4)
        // -------------------------------------------------------------------
        if (voices[VOICE_LOW_TOM].isActive())
        {
            VoiceState& v = voices[VOICE_LOW_TOM];
            double t = v.elapsedSamples / static_cast<double>(sampleRate);

            float amp = 0.0f;
            if (t < static_cast<double>(lowTomAttack))
            {
                amp = static_cast<float>(t / lowTomAttack);
            }
            else
            {
                float tDecay = static_cast<float>(t - lowTomAttack);
                amp = std::exp(-tDecay * (6.908f / lowTomDecay));
            }

            if (amp < 0.0001f)
            {
                v.phase = VoiceState::Phase::IDLE;
                amp = 0.0f;
            }

            if (v.isActive())
            {
                float startFreq = 120.0f * lowTomTuneMultiplier;
                float endFreq   = 80.0f  * lowTomTuneMultiplier;
                float freq = endFreq + (startFreq - endFreq) * std::exp(-(float)t * 20.0f);

                v.oscPhase[0] += freq / sampleRate;
                if (v.oscPhase[0] >= 1.0f) v.oscPhase[0] -= 1.0f;

                float sineOut  = std::sin(v.oscPhase[0] * juce::MathConstants<float>::twoPi);
                float noiseTex = (noise.nextFloat() * 2.0f - 1.0f) * 0.05f;
                float out = (sineOut + noiseTex) * amp * v.velocity * lowTomLevel;

                accumL += out * lowTomPanL;
                accumR += out * lowTomPanR;
            }
        }

        // -------------------------------------------------------------------
        // MID TOM (Voice 5)
        // -------------------------------------------------------------------
        if (voices[VOICE_MID_TOM].isActive())
        {
            VoiceState& v = voices[VOICE_MID_TOM];
            double t = v.elapsedSamples / static_cast<double>(sampleRate);

            float amp = 0.0f;
            if (t < static_cast<double>(midTomAttack))
            {
                amp = static_cast<float>(t / midTomAttack);
            }
            else
            {
                float tDecay = static_cast<float>(t - midTomAttack);
                amp = std::exp(-tDecay * (6.908f / midTomDecay));
            }

            if (amp < 0.0001f)
            {
                v.phase = VoiceState::Phase::IDLE;
                amp = 0.0f;
            }

            if (v.isActive())
            {
                float startFreq = 170.0f * midTomTuneMultiplier;
                float endFreq   = 120.0f * midTomTuneMultiplier;
                float freq = endFreq + (startFreq - endFreq) * std::exp(-(float)t * 25.0f);

                v.oscPhase[0] += freq / sampleRate;
                if (v.oscPhase[0] >= 1.0f) v.oscPhase[0] -= 1.0f;

                float sineOut  = std::sin(v.oscPhase[0] * juce::MathConstants<float>::twoPi);
                float noiseTex = (noise.nextFloat() * 2.0f - 1.0f) * 0.05f;
                float out = (sineOut + noiseTex) * amp * v.velocity * midTomLevel;

                accumL += out * midTomPanL;
                accumR += out * midTomPanR;
            }
        }

        // -------------------------------------------------------------------
        // HI TOM (Voice 6)
        // -------------------------------------------------------------------
        if (voices[VOICE_HI_TOM].isActive())
        {
            VoiceState& v = voices[VOICE_HI_TOM];
            double t = v.elapsedSamples / static_cast<double>(sampleRate);

            float amp = 0.0f;
            if (t < static_cast<double>(hiTomAttack))
            {
                amp = static_cast<float>(t / hiTomAttack);
            }
            else
            {
                float tDecay = static_cast<float>(t - hiTomAttack);
                amp = std::exp(-tDecay * (6.908f / hiTomDecay));
            }

            if (amp < 0.0001f)
            {
                v.phase = VoiceState::Phase::IDLE;
                amp = 0.0f;
            }

            if (v.isActive())
            {
                float startFreq = 220.0f * hiTomTuneMultiplier;
                float endFreq   = 160.0f * hiTomTuneMultiplier;
                float freq = endFreq + (startFreq - endFreq) * std::exp(-(float)t * 28.0f);

                v.oscPhase[0] += freq / sampleRate;
                if (v.oscPhase[0] >= 1.0f) v.oscPhase[0] -= 1.0f;

                float sineOut  = std::sin(v.oscPhase[0] * juce::MathConstants<float>::twoPi);
                float noiseTex = (noise.nextFloat() * 2.0f - 1.0f) * 0.05f;
                float out = (sineOut + noiseTex) * amp * v.velocity * hiTomLevel;

                accumL += out * hiTomPanL;
                accumR += out * hiTomPanR;
            }
        }

        // -------------------------------------------------------------------
        // OPEN HAT (Voice 8) - same 6-oscillator architecture as ClosedHat
        // -------------------------------------------------------------------
        if (voices[VOICE_OPEN_HAT].isActive())
        {
            VoiceState& v = voices[VOICE_OPEN_HAT];
            double t = v.elapsedSamples / static_cast<double>(sampleRate);

            float amp = 0.0f;
            if (t < static_cast<double>(openHatAttack))
            {
                amp = static_cast<float>(t / openHatAttack);
            }
            else
            {
                float tDecay = static_cast<float>(t - openHatAttack);
                amp = std::exp(-tDecay * (6.908f / openHatDecay));
            }

            if (amp < 0.0001f)
            {
                v.phase = VoiceState::Phase::IDLE;
                amp = 0.0f;
            }

            if (v.isActive())
            {
                float baseFreq = 400.0f * openHatTuneMultiplier;
                float sumOsc   = 0.0f;

                for (int o = 0; o < 6; ++o)
                {
                    float freq = baseFreq * HAT_RATIOS[o];
                    v.oscPhase[o] += freq / sampleRate;
                    if (v.oscPhase[o] >= 1.0f) v.oscPhase[o] -= 1.0f;
                    sumOsc += (v.oscPhase[o] < 0.5f) ? 1.0f : -1.0f;
                }
                sumOsc /= 6.0f;

                float filtered = openHatFilter.processSample(sumOsc);
                float out = filtered * amp * v.velocity * openHatLevel;

                accumL += out * openHatPanL;
                accumR += out * openHatPanR;
            }
        }

        // -------------------------------------------------------------------
        // RIDE (Voice 9) - 6 inharmonic oscillators with ride ratios
        // -------------------------------------------------------------------
        if (voices[VOICE_RIDE].isActive())
        {
            VoiceState& v = voices[VOICE_RIDE];
            double t = v.elapsedSamples / static_cast<double>(sampleRate);

            float amp = 0.0f;
            if (t < static_cast<double>(rideAttack))
            {
                amp = static_cast<float>(t / rideAttack);
            }
            else
            {
                float tDecay = static_cast<float>(t - rideAttack);
                amp = std::exp(-tDecay * (6.908f / rideDecay));
            }

            if (amp < 0.0001f)
            {
                v.phase = VoiceState::Phase::IDLE;
                amp = 0.0f;
            }

            if (v.isActive())
            {
                // Different inharmonic ratios from hi-hat for ride character
                static const float RIDE_RATIOS[6] = { 1.0f, 1.48f, 1.82f, 2.51f, 2.92f, 3.44f };
                float baseFreq = 280.0f * rideTuneMultiplier;
                float sumOsc   = 0.0f;

                for (int o = 0; o < 6; ++o)
                {
                    float freq = baseFreq * RIDE_RATIOS[o];
                    v.oscPhase[o] += freq / sampleRate;
                    if (v.oscPhase[o] >= 1.0f) v.oscPhase[o] -= 1.0f;
                    sumOsc += (v.oscPhase[o] < 0.5f) ? 1.0f : -1.0f;
                }
                sumOsc /= 6.0f;

                // Two-stage filter: HPF removes low content, BPF adds metallic "ping"
                float hpOut = rideHpFilter.processSample(sumOsc);
                float bpOut = rideBpFilter.processSample(hpOut);

                float out = bpOut * amp * v.velocity * rideLevel;
                accumL += out * ridePanL;
                accumR += out * ridePanR;
            }
        }

        // -------------------------------------------------------------------
        // CRASH (Voice 10) - 6 oscillators + noise layer for cymbal wash
        // -------------------------------------------------------------------
        if (voices[VOICE_CRASH].isActive())
        {
            VoiceState& v = voices[VOICE_CRASH];
            double t = v.elapsedSamples / static_cast<double>(sampleRate);

            float amp = 0.0f;
            if (t < static_cast<double>(crashAttack))
            {
                amp = static_cast<float>(t / crashAttack);
            }
            else
            {
                float tDecay = static_cast<float>(t - crashAttack);
                amp = std::exp(-tDecay * (6.908f / crashDecay));
            }

            if (amp < 0.0001f)
            {
                v.phase = VoiceState::Phase::IDLE;
                amp = 0.0f;
            }

            if (v.isActive())
            {
                // Same inharmonic ratios as hi-hat but higher base frequency
                static const float CRASH_RATIOS[6] = { 1.0f, 1.342f, 1.667f, 2.000f, 2.267f, 2.756f };
                float baseFreq = 320.0f * crashTuneMultiplier;
                float sumOsc   = 0.0f;

                for (int o = 0; o < 6; ++o)
                {
                    float freq = baseFreq * CRASH_RATIOS[o];
                    v.oscPhase[o] += freq / sampleRate;
                    if (v.oscPhase[o] >= 1.0f) v.oscPhase[o] -= 1.0f;
                    sumOsc += (v.oscPhase[o] < 0.5f) ? 1.0f : -1.0f;
                }
                sumOsc /= 6.0f;

                // 30% noise layer blended in for dense cymbal wash
                float noiseLayer = (noise.nextFloat() * 2.0f - 1.0f) * 0.3f;
                float mixed = sumOsc * 0.7f + noiseLayer;

                // Two-stage filter: HPF for air, BPF for shimmer
                float hpOut = crashHpFilter.processSample(mixed);
                float bpOut = crashBpFilter.processSample(hpOut);

                float out = bpOut * amp * v.velocity * crashLevel;
                accumL += out * crashPanL;
                accumR += out * crashPanR;
            }
        }

        // Apply MasterLevel and write to output buffer
        dataL[i] = accumL * masterLevel;
        dataR[i] = accumR * masterLevel;

        // Advance elapsed samples for active voices only
        for (auto& v : voices)
            if (v.isActive()) v.elapsedSamples += 1.0;
    }

    // -----------------------------------------------------------------------
    // 4. FX Module - runs on full block after per-sample voice synthesis
    // -----------------------------------------------------------------------
    {
        // Read FX parameters once
        const int   fxMode = static_cast<int>(parameters.getRawParameterValue("FXMode")->load());
        const float fxMix  = parameters.getRawParameterValue("FXMix")->load();

        dryWetMixer.setWetMixProportion(fxMix);

        // Create AudioBlock from the already-written buffer
        juce::dsp::AudioBlock<float> block(buffer);

        // Capture dry signal before FX processing
        dryWetMixer.pushDrySamples(block);

        // Apply selected FX mode in-place
        switch (fxMode)
        {
            case 0: applyBitCrusher(buffer); break;
            case 1: applyTubeDrive(buffer);  break;
            case 2: applyJunoChorus(buffer); break;
            case 3: applySlapDelay(buffer);  break;
            default: break;
        }

        // Blend dry + wet
        dryWetMixer.mixWetSamples(block);
    }
}

//==============================================================================
// FX Methods (Phase 3.3)
//==============================================================================

//------------------------------------------------------------------------------
// 8-Bit Crusher: drive, bit reduction, and sample-rate reduction (hold)
//------------------------------------------------------------------------------
void NineONineAudioProcessor::applyBitCrusher(juce::AudioBuffer<float>& buffer)
{
    const float drive     = parameters.getRawParameterValue("FX8_Drive")->load();
    const float srReduce  = parameters.getRawParameterValue("FX8_SRReduce")->load();

    // FX8_BitDepth is AudioParameterChoice with choices "4".."16" (indices 0-12)
    // getRawParameterValue returns the choice index as float (0.0 - 12.0)
    const float bitDepthF = parameters.getRawParameterValue("FX8_BitDepth")->load();
    const int   bitDepth  = juce::jlimit(4, 16, static_cast<int>(std::round(bitDepthF)) + 4);

    const float inputGain = 1.0f + drive * 4.0f;
    const float scale     = std::pow(2.0f, static_cast<float>(bitDepth - 1));
    const int   holdLen   = juce::jmax(1, static_cast<int>(srReduce));

    for (int ch = 0; ch < buffer.getNumChannels(); ++ch)
    {
        auto* data = buffer.getWritePointer(ch);
        int   localCounter = 0;
        float lastHeld     = 0.0f;

        for (int i = 0; i < buffer.getNumSamples(); ++i)
        {
            float driven    = juce::jlimit(-1.0f, 1.0f, data[i] * inputGain);
            float quantized = std::round(driven * scale) / scale;

            ++localCounter;
            if (localCounter >= holdLen)
            {
                localCounter = 0;
                lastHeld     = quantized;
            }
            data[i] = lastHeld;
        }
    }
}

//------------------------------------------------------------------------------
// Tube Drive: soft-clip saturation with tone shelf + asymmetric bias
//------------------------------------------------------------------------------
void NineONineAudioProcessor::applyTubeDrive(juce::AudioBuffer<float>& buffer)
{
    const float drive = parameters.getRawParameterValue("FXTube_Drive")->load();
    const float tone  = parameters.getRawParameterValue("FXTube_Tone")->load();
    const float bias  = parameters.getRawParameterValue("FXTube_Bias")->load();

    const float preGain    = 1.0f + drive * 19.0f;
    const float biasOffset = (bias - 0.5f) * 0.3f;
    const float normFactor = 1.0f / std::tanh(preGain);

    // Tone: -6dB to +6dB high shelf at 4kHz (tone=0 dark, tone=1 bright)
    const float shelfGainDB = (tone - 0.5f) * 12.0f;
    const float shelfGain   = std::pow(10.0f, shelfGainDB / 20.0f);
    auto toneCoeffs = juce::dsp::IIR::Coefficients<float>::makeHighShelf(
        currentSampleRate, 4000.0f, 0.707f, shelfGain);
    tubeToneFilterL.coefficients = toneCoeffs;
    tubeToneFilterR.coefficients = toneCoeffs;

    auto* dataL = buffer.getWritePointer(0);
    auto* dataR = (buffer.getNumChannels() > 1) ? buffer.getWritePointer(1) : dataL;

    for (int i = 0; i < buffer.getNumSamples(); ++i)
    {
        // Left channel
        float drivenL  = dataL[i] * preGain + biasOffset;
        float clippedL = std::tanh(drivenL) * normFactor;
        dataL[i]       = tubeToneFilterL.processSample(clippedL);

        // Right channel
        float drivenR  = dataR[i] * preGain + biasOffset;
        float clippedR = std::tanh(drivenR) * normFactor;
        dataR[i]       = tubeToneFilterR.processSample(clippedR);
    }
}

//------------------------------------------------------------------------------
// JUNO Chorus: BBD-style LFO-modulated delay chorus (Mode I + II)
//------------------------------------------------------------------------------
void NineONineAudioProcessor::applyJunoChorus(juce::AudioBuffer<float>& buffer)
{
    const float rate  = parameters.getRawParameterValue("FXChorus_Rate")->load();
    const float depth = parameters.getRawParameterValue("FXChorus_Depth")->load();

    // FXChorus_Mode is AudioParameterChoice (0=JUNO-I, 1=JUNO-II)
    const float modeF = parameters.getRawParameterValue("FXChorus_Mode")->load();
    const int   mode  = static_cast<int>(std::round(modeF));

    auto* dataL = buffer.getWritePointer(0);
    auto* dataR = (buffer.getNumChannels() > 1) ? buffer.getWritePointer(1) : dataL;

    const float sampleRateF = static_cast<float>(currentSampleRate);
    const float lfoInc      = rate / sampleRateF;
    const float baseDelay   = 0.006f * sampleRateF;   // 6ms centre
    const float modRange    = 0.003f * sampleRateF;   // ±3ms

    for (int i = 0; i < buffer.getNumSamples(); ++i)
    {
        // Advance LFO
        chorusLfoPhase += lfoInc;
        if (chorusLfoPhase >= 1.0f) chorusLfoPhase -= 1.0f;

        float lfo1 = std::sin(chorusLfoPhase * juce::MathConstants<float>::twoPi);
        // Mode 0: anti-phase (stereo spread); Mode 1: slightly detuned second LFO
        float lfo2 = (mode == 0)
            ? -lfo1
            : std::sin(chorusLfoPhase * juce::MathConstants<float>::twoPi * 1.18f
                       + juce::MathConstants<float>::pi);

        float delayL = juce::jlimit(1.0f, 8191.0f, baseDelay + depth * modRange * lfo1);
        float delayR = juce::jlimit(1.0f, 8191.0f, baseDelay + depth * modRange * lfo2);

        // Mono mix into BBD input
        float monoIn = (dataL[i] + dataR[i]) * 0.5f;

        chorusDelayL.pushSample(0, monoIn);
        chorusDelayR.pushSample(0, monoIn);

        chorusDelayL.setDelay(delayL);
        chorusDelayR.setDelay(delayR);

        dataL[i] = chorusDelayL.popSample(0);
        dataR[i] = chorusDelayR.popSample(0);
    }
}

//------------------------------------------------------------------------------
// Slap Delay: short feedback delay with low-pass tone filter on feedback path
//------------------------------------------------------------------------------
void NineONineAudioProcessor::applySlapDelay(juce::AudioBuffer<float>& buffer)
{
    const float delayTime = parameters.getRawParameterValue("FXSlap_Time")->load();
    const float feedback  = parameters.getRawParameterValue("FXSlap_Feedback")->load();
    const float tone      = parameters.getRawParameterValue("FXSlap_Tone")->load();

    // Tone: 500Hz + tone * 7500Hz cutoff range
    const float cutoff = 500.0f + tone * 7500.0f;
    auto toneCoeffs = juce::dsp::IIR::Coefficients<float>::makeLowPass(
        currentSampleRate, cutoff, 0.707f);
    slapToneFilterL.coefficients = toneCoeffs;
    slapToneFilterR.coefficients = toneCoeffs;

    const int   delaySamples = juce::jmax(1, static_cast<int>(delayTime * currentSampleRate));
    const float delayF       = static_cast<float>(delaySamples);

    slapDelayL.setDelay(delayF);
    slapDelayR.setDelay(delayF);

    auto* dataL = buffer.getWritePointer(0);
    auto* dataR = (buffer.getNumChannels() > 1) ? buffer.getWritePointer(1) : dataL;

    for (int i = 0; i < buffer.getNumSamples(); ++i)
    {
        // Write dry + feedback into delay line
        slapDelayL.pushSample(0, dataL[i] + slapFeedbackL);
        slapDelayR.pushSample(0, dataR[i] + slapFeedbackR);

        // Read delayed output
        float delayOutL = slapDelayL.popSample(0);
        float delayOutR = slapDelayR.popSample(0);

        // Apply tone filter to feedback path
        slapFeedbackL = slapToneFilterL.processSample(delayOutL) * feedback;
        slapFeedbackR = slapToneFilterR.processSample(delayOutR) * feedback;

        // Output = delayed signal (dry/wet blend handled by DryWetMixer)
        dataL[i] = delayOutL;
        dataR[i] = delayOutR;
    }
}

//==============================================================================
// Editor
//==============================================================================
juce::AudioProcessorEditor* NineONineAudioProcessor::createEditor()
{
    return new NineONineAudioProcessorEditor(*this);
}

//==============================================================================
// State Management - DAW preset save/load
//==============================================================================
void NineONineAudioProcessor::getStateInformation(juce::MemoryBlock& destData)
{
    auto state = parameters.copyState();
    std::unique_ptr<juce::XmlElement> xml(state.createXml());
    copyXmlToBinary(*xml, destData);
}

void NineONineAudioProcessor::setStateInformation(const void* data, int sizeInBytes)
{
    std::unique_ptr<juce::XmlElement> xmlState(getXmlFromBinary(data, sizeInBytes));

    if (xmlState != nullptr && xmlState->hasTagName(parameters.state.getType()))
        parameters.replaceState(juce::ValueTree::fromXml(*xmlState));
}

//==============================================================================
// Plugin factory function
//==============================================================================
juce::AudioProcessor* JUCE_CALLTYPE createPluginFilter()
{
    return new NineONineAudioProcessor();
}
