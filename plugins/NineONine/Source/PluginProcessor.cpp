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

    // Reset all voices to IDLE state
    for (auto& voice : voices)
    {
        voice.phase = VoiceState::Phase::IDLE;
        voice.envGain = 0.0f;
        voice.velocity = 0.0f;
        voice.elapsedSamples = 0.0;
        for (auto& p : voice.oscPhase) p = 0.0f;
        voice.oscPhase2 = 0.0f;
    }

    juce::ignoreUnused(samplesPerBlock);
}

void NineONineAudioProcessor::releaseResources()
{
    // Nothing to release in Stage 1 - DSP resources added in Stage 2
}

//==============================================================================
// processBlock - Stage 1: MIDI parsing skeleton, no audio output
//==============================================================================
void NineONineAudioProcessor::processBlock(juce::AudioBuffer<float>& buffer, juce::MidiBuffer& midiMessages)
{
    juce::ScopedNoDenormals noDenormals;

    // Clear output buffer - Stage 1 is silent
    buffer.clear();

    // Parse MIDI messages - trigger voice state machine
    for (const auto metadata : midiMessages)
    {
        auto msg = metadata.getMessage();

        if (msg.isNoteOn())
        {
            int note = msg.getNoteNumber();
            float velocity = msg.getVelocity() / 127.0f;

            if (note >= 0 && note < 128 && NOTE_TO_VOICE[note] >= 0)
            {
                int voiceIdx = NOTE_TO_VOICE[note];

                // Choke group: Closed hat chokes open hat
                // Must process choke BEFORE triggering closed hat
                if (voiceIdx == VOICE_CLOSED_HAT)
                    voices[VOICE_OPEN_HAT].triggerChoke();

                voices[voiceIdx].trigger(velocity);
            }
        }
        // Note-off: ignored - drums are one-shot, no sustain needed
    }

    // Audio synthesis will be added in Stage 2 (DSP implementation)
    // For Stage 1: output is silent (buffer cleared above)
    //
    // Stage 2 will add:
    // - Voice synthesis (kick, snare, hats, toms, etc.)
    // - Master bus accumulation with pan/level
    // - FX module processing
    // - Example parameter access (real-time safe):
    //   auto* masterLevelPtr = parameters.getRawParameterValue("MasterLevel");
    //   float masterLevel = masterLevelPtr->load();  // Atomic read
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
