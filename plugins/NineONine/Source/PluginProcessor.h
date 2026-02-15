#pragma once

#include <juce_audio_processors/juce_audio_processors.h>
#include <juce_dsp/juce_dsp.h>

//==============================================================================
// Voice state for all 11 drum voices.
// Envelope state machine: IDLE -> ATTACK -> DECAY -> IDLE
// No synthesis yet - synthesis added in Stage 2.
//==============================================================================
struct VoiceState
{
    enum class Phase { IDLE, ATTACK, DECAY } phase = Phase::IDLE;
    float envGain = 0.0f;
    float velocity = 0.0f;
    double elapsedSamples = 0.0;

    // Oscillator state (used in Stage 2 synthesis)
    float oscPhase[6] = {};    // For multi-oscillator voices (hats, ride, crash)
    float oscPhase2 = 0.0f;   // Secondary oscillator (snare tone)

    void trigger(float vel)
    {
        velocity = vel;
        elapsedSamples = 0.0;
        phase = Phase::ATTACK;
        envGain = 0.0f;
        for (auto& p : oscPhase) p = 0.0f;
        oscPhase2 = 0.0f;
    }

    void triggerChoke()
    {
        // Fast fade-out for open hat choke - implemented in Stage 2
        phase = Phase::IDLE;
        envGain = 0.0f;
    }

    bool isActive() const { return phase != Phase::IDLE; }
};

//==============================================================================
// NineONineAudioProcessor
//==============================================================================
class NineONineAudioProcessor : public juce::AudioProcessor
{
public:
    NineONineAudioProcessor();
    ~NineONineAudioProcessor() override;

    void prepareToPlay(double sampleRate, int samplesPerBlock) override;
    void releaseResources() override;
    void processBlock(juce::AudioBuffer<float>&, juce::MidiBuffer&) override;

    juce::AudioProcessorEditor* createEditor() override;
    bool hasEditor() const override { return true; }

    const juce::String getName() const override { return "NineONine"; }

    // Instrument - accepts MIDI input, produces no MIDI output
    bool acceptsMidi() const override { return true; }
    bool producesMidi() const override { return false; }
    bool isMidiEffect() const override { return false; }
    double getTailLengthSeconds() const override { return 0.0; }

    int getNumPrograms() override { return 1; }
    int getCurrentProgram() override { return 0; }
    void setCurrentProgram(int) override {}
    const juce::String getProgramName(int) override { return {}; }
    void changeProgramName(int, const juce::String&) override {}

    void getStateInformation(juce::MemoryBlock& destData) override;
    void setStateInformation(const void* data, int sizeInBytes) override;

    // APVTS - public so editor can access parameters
    juce::AudioProcessorValueTreeState parameters;

private:
    static juce::AudioProcessorValueTreeState::ParameterLayout createParameterLayout();

    // 11 drum voices - indexed 0-10
    // Kick=0, Snare=1, RimShot=2, Clap=3, LowTom=4, MidTom=5, HiTom=6,
    // ClosedHat=7, OpenHat=8, Ride=9, Crash=10
    VoiceState voices[11];

    // MIDI note to voice index lookup table (128 entries, -1 = unassigned)
    // GM drum map: 36=Kick, 38=Snare, 37=RimShot, 39=Clap,
    //              45=LowTom, 47=MidTom, 50=HiTom,
    //              42=ClosedHat, 46=OpenHat, 51=Ride, 49=Crash
    static const int NOTE_TO_VOICE[128];

    // Voice index constants for readability
    static constexpr int VOICE_KICK       = 0;
    static constexpr int VOICE_SNARE      = 1;
    static constexpr int VOICE_RIMSHOT    = 2;
    static constexpr int VOICE_CLAP       = 3;
    static constexpr int VOICE_LOW_TOM    = 4;
    static constexpr int VOICE_MID_TOM    = 5;
    static constexpr int VOICE_HI_TOM     = 6;
    static constexpr int VOICE_CLOSED_HAT = 7;
    static constexpr int VOICE_OPEN_HAT   = 8;
    static constexpr int VOICE_RIDE       = 9;
    static constexpr int VOICE_CRASH      = 10;

    double currentSampleRate = 44100.0;
    int currentBlockSize = 512;

    // DSP Components for voice synthesis (Phase 3.1)
    // Snare: bandpass filter on noise layer (1.5kHz, Q=2.0)
    juce::dsp::IIR::Filter<float> snareNoiseFilter;
    // ClosedHat: highpass filter for metallic character (7kHz)
    juce::dsp::IIR::Filter<float> closedHatFilter;

    // DSP Components added in Phase 3.2
    // RimShot: bandpass filter (1.2kHz, Q=4.0)
    juce::dsp::IIR::Filter<float> rimShotFilter;
    // Clap: bandpass filter (1.2kHz, Q=2.0) - 4 instances for 4 burst stages
    juce::dsp::IIR::Filter<float> clapFilter[4];
    // OpenHat: highpass filter (7kHz) - same cutoff as ClosedHat
    juce::dsp::IIR::Filter<float> openHatFilter;
    // Ride: highpass (5kHz) + bandpass (9kHz) for metallic ping
    juce::dsp::IIR::Filter<float> rideHpFilter;
    juce::dsp::IIR::Filter<float> rideBpFilter;
    // Crash: highpass (4kHz) + bandpass (8kHz) for cymbal wash
    juce::dsp::IIR::Filter<float> crashHpFilter;
    juce::dsp::IIR::Filter<float> crashBpFilter;

    // PRNG for noise generation (white noise for kick click, snare noise, etc.)
    juce::Random noise;

    // -----------------------------------------------------------------------
    // FX Module (Phase 3.3)
    // -----------------------------------------------------------------------

    // Dry/wet blending for all FX modes
    juce::dsp::DryWetMixer<float> dryWetMixer;

    // 8-Bit Crusher state (custom, no JUCE class needed)
    int   bitCrusherHoldCounter = 0;
    float bitCrusherLastValue[2] = { 0.0f, 0.0f };  // L and R held values

    // Tube Drive: tanh saturation + IIR tone shelf post-saturation
    juce::dsp::IIR::Filter<float> tubeToneFilterL;
    juce::dsp::IIR::Filter<float> tubeToneFilterR;

    // JUNO Chorus: BBD-style delay lines with LFO modulation
    juce::dsp::DelayLine<float, juce::dsp::DelayLineInterpolationTypes::Lagrange3rd> chorusDelayL { 8192 };
    juce::dsp::DelayLine<float, juce::dsp::DelayLineInterpolationTypes::Lagrange3rd> chorusDelayR { 8192 };
    float chorusLfoPhase = 0.0f;

    // Slap Delay: circular buffer delay with feedback and tone filter
    juce::dsp::DelayLine<float, juce::dsp::DelayLineInterpolationTypes::Linear> slapDelayL { 48000 };
    juce::dsp::DelayLine<float, juce::dsp::DelayLineInterpolationTypes::Linear> slapDelayR { 48000 };
    float slapFeedbackL = 0.0f;
    float slapFeedbackR = 0.0f;
    juce::dsp::IIR::Filter<float> slapToneFilterL;
    juce::dsp::IIR::Filter<float> slapToneFilterR;

    // FX helper methods
    void applyBitCrusher(juce::AudioBuffer<float>& buffer);
    void applyTubeDrive(juce::AudioBuffer<float>& buffer);
    void applyJunoChorus(juce::AudioBuffer<float>& buffer);
    void applySlapDelay(juce::AudioBuffer<float>& buffer);

    JUCE_DECLARE_NON_COPYABLE_WITH_LEAK_DETECTOR(NineONineAudioProcessor)
};
