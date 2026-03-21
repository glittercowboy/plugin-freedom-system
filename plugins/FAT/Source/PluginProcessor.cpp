#include "PluginProcessor.h"
#include "PluginEditor.h"

#include <cmath>

juce::AudioProcessorValueTreeState::ParameterLayout FATAudioProcessor::createParameterLayout()
{
    juce::AudioProcessorValueTreeState::ParameterLayout layout;

    // attack — amplitude envelope attack time (seconds)
    layout.add(std::make_unique<juce::AudioParameterFloat>(
        juce::ParameterID { "attack", 1 },
        "Attack",
        juce::NormalisableRange<float>(0.001f, 0.5f, 0.001f, 1.0f),
        0.02f,
        "s"
    ));

    // release — amplitude envelope release time (seconds)
    layout.add(std::make_unique<juce::AudioParameterFloat>(
        juce::ParameterID { "release", 1 },
        "Release",
        juce::NormalisableRange<float>(0.001f, 2.0f, 0.001f, 1.0f),
        0.05f,
        "s"
    ));

    // width — stereo width (-1.0 = mono, 0.0 = original, +1.0 = max wide)
    layout.add(std::make_unique<juce::AudioParameterFloat>(
        juce::ParameterID { "width", 1 },
        "Width",
        juce::NormalisableRange<float>(-1.0f, 1.0f, 0.01f, 1.0f),
        0.0f,
        ""
    ));

    // distortion — harmonic saturation amount (0.0 = clean, 1.0 = heavy)
    layout.add(std::make_unique<juce::AudioParameterFloat>(
        juce::ParameterID { "distortion", 1 },
        "Distortion",
        juce::NormalisableRange<float>(0.0f, 1.0f, 0.01f, 1.0f),
        0.0f,
        ""
    ));

    // sub_boost — low-frequency shelf boost in dB
    layout.add(std::make_unique<juce::AudioParameterFloat>(
        juce::ParameterID { "sub_boost", 1 },
        "Sub Boost",
        juce::NormalisableRange<float>(0.0f, 12.0f, 0.1f, 1.0f),
        0.0f,
        "dB"
    ));

    return layout;
}

FATAudioProcessor::FATAudioProcessor()
    : AudioProcessor(BusesProperties()
                        .withOutput("Output", juce::AudioChannelSet::stereo(), true))
    , parameters(*this, nullptr, "Parameters", createParameterLayout())
{
    formatManager.registerBasicFormats();
}

FATAudioProcessor::~FATAudioProcessor()
{
}

void FATAudioProcessor::prepareToPlay(double sampleRate, int samplesPerBlock)
{
    currentSampleRate = sampleRate;

    // Reset voice state
    voicePhase = VoicePhase::IDLE;
    playbackPosition = 0.0;
    playbackRate = 1.0;
    currentAmp = 0.0f;
    attackSamplesElapsed = 0;
    releaseSamplesElapsed = 0;
    releaseStartAmp = 0.0f;

    // Prepare sub boost IIR filter
    juce::dsp::ProcessSpec spec;
    spec.sampleRate = sampleRate;
    spec.maximumBlockSize = static_cast<juce::uint32>(samplesPerBlock);
    spec.numChannels = 2;
    subBoostFilter.prepare(spec);

    // Initialize to unity (flat) coefficients
    float gainLinear = juce::Decibels::decibelsToGain(0.0f);
    *subBoostFilter.state = *juce::dsp::IIR::Coefficients<float>::makeLowShelf(
        sampleRate, 60.0f, 0.707f, gainLinear);
    lastSubBoostDb = 0.0f;

    subBoostFilter.reset();

    juce::ignoreUnused(samplesPerBlock);
}

void FATAudioProcessor::releaseResources()
{
}

bool FATAudioProcessor::isBusesLayoutSupported(const BusesLayout& layouts) const
{
    // Instrument: output only, no input bus
    if (layouts.getMainOutputChannelSet() != juce::AudioChannelSet::stereo())
        return false;

    return true;
}

void FATAudioProcessor::processBlock(juce::AudioBuffer<float>& buffer, juce::MidiBuffer& midiMessages)
{
    juce::ScopedNoDenormals noDenormals;

    auto totalSamples = buffer.getNumSamples();
    buffer.clear();

    // Read envelope parameters (atomic — real-time safe)
    float attackTime  = parameters.getRawParameterValue("attack")->load();
    float releaseTime = parameters.getRawParameterValue("release")->load();
    float widthValue  = parameters.getRawParameterValue("width")->load();
    float distortion  = parameters.getRawParameterValue("distortion")->load();
    float subBoostDb  = parameters.getRawParameterValue("sub_boost")->load();

    int attackSamples  = juce::jmax(1, (int)(attackTime  * currentSampleRate));
    int releaseSamples = juce::jmax(1, (int)(releaseTime * currentSampleRate));

    // Update sub boost IIR coefficients if changed
    if (std::abs(subBoostDb - lastSubBoostDb) > 0.001f)
    {
        float gainLinear = juce::Decibels::decibelsToGain(subBoostDb);
        *subBoostFilter.state = *juce::dsp::IIR::Coefficients<float>::makeLowShelf(
            currentSampleRate, 60.0f, 0.707f, gainLinear);
        lastSubBoostDb = subBoostDb;
    }

    // Process MIDI events
    for (const auto metadata : midiMessages)
    {
        auto msg = metadata.getMessage();
        if (msg.isNoteOn())
        {
            playbackPosition = 0.0;
            voicePhase = VoicePhase::ATTACK;
            velocity = msg.getVelocity() / 127.0f;
            attackSamplesElapsed = 0;
            releaseSamplesElapsed = 0;
            currentAmp = 0.0f;
            // Pitch ratio: C3 (MIDI 60) = 1.0x, semitone ratio = 2^(1/12)
            playbackRate = std::pow(2.0, (msg.getNoteNumber() - 60) / 12.0);

            // Notify UI: voice is now active (must be on message thread)
            if (onActiveStateChanged)
                juce::MessageManager::callAsync([this] { if (onActiveStateChanged) onActiveStateChanged(true); });
        }
        else if (msg.isNoteOff() && voicePhase != VoicePhase::IDLE)
        {
            voicePhase = VoicePhase::RELEASE;
            releaseStartAmp = currentAmp;
            releaseSamplesElapsed = 0;
        }
    }

    if (voicePhase == VoicePhase::IDLE || !sampleLoaded.load() || sampleBuffer == nullptr)
        return;

    auto* leftOut  = buffer.getWritePointer(0);
    auto* rightOut = buffer.getWritePointer(1);

    // Lock-free snapshot of sample buffer pointer (safe for audio thread)
    const auto* buf = sampleBuffer.get();
    const auto* leftSrc  = buf->getReadPointer(0);
    const auto* rightSrc = buf->getReadPointer(1);
    int bufLen = buf->getNumSamples();

    // Precompute distortion drive values outside per-sample loop
    float drive = 1.0f + distortion * 9.0f;
    float tanhDrive = std::tanh(drive);

    for (int i = 0; i < totalSamples; ++i)
    {
        // --- Envelope ---
        float amp = 0.0f;

        if (voicePhase == VoicePhase::ATTACK)
        {
            amp = (attackSamples > 0)
                ? juce::jmin(1.0f, (float)attackSamplesElapsed / (float)attackSamples)
                : 1.0f;
            attackSamplesElapsed++;

            if (attackSamplesElapsed >= attackSamples)
                voicePhase = VoicePhase::SUSTAIN;
        }
        else if (voicePhase == VoicePhase::SUSTAIN)
        {
            amp = 1.0f;
        }
        else if (voicePhase == VoicePhase::RELEASE)
        {
            amp = (releaseSamples > 0)
                ? releaseStartAmp * juce::jmax(0.0f, 1.0f - (float)releaseSamplesElapsed / (float)releaseSamples)
                : 0.0f;
            releaseSamplesElapsed++;

            // CRITICAL: ONLY deactivate after release phase fully completes
            // NEVER test amp < threshold unconditionally (kills voice at t=0 during attack!)
            if (releaseSamplesElapsed >= releaseSamples)
            {
                voicePhase = VoicePhase::IDLE;
                amp = 0.0f;

                // Notify UI: voice is now silent (must be on message thread)
                if (onActiveStateChanged)
                    juce::MessageManager::callAsync([this] { if (onActiveStateChanged) onActiveStateChanged(false); });
            }
        }

        currentAmp = amp;
        float outputGain = amp * velocity;

        // --- Pitch-Shifted Sample Readout (linear interpolation) ---
        float sampleL = 0.0f, sampleR = 0.0f;

        if (playbackPosition < (double)(bufLen - 1))
        {
            int pos0 = (int)playbackPosition;
            int pos1 = juce::jmin(pos0 + 1, bufLen - 1);
            float frac = (float)(playbackPosition - pos0);

            sampleL = leftSrc[pos0]  + frac * (leftSrc[pos1]  - leftSrc[pos0]);
            sampleR = rightSrc[pos0] + frac * (rightSrc[pos1] - rightSrc[pos0]);
        }
        // Past end of sample: output zeros, envelope continues to fade

        playbackPosition += playbackRate;

        // Apply envelope and velocity
        sampleL *= outputGain;
        sampleR *= outputGain;

        // --- Stereo Width (Mid-Side processing) ---
        // sideGain = 1.0 + width: -1→0 (mono), 0→1 (original), +1→2 (wide)
        float sideGain = 1.0f + widthValue;
        float mid  = (sampleL + sampleR) * 0.5f;
        float side = (sampleL - sampleR) * 0.5f;
        sampleL = mid + side * sideGain;
        sampleR = mid - side * sideGain;

        // --- Harmonic Distortion (tanh soft clip) ---
        // output = tanh(drive * input) / tanh(drive)
        // At distortion=0: drive=1, near-linear
        if (distortion > 0.001f)
        {
            sampleL = std::tanh(drive * sampleL) / tanhDrive;
            sampleR = std::tanh(drive * sampleR) / tanhDrive;
        }

        leftOut[i]  = sampleL;
        rightOut[i] = sampleR;

        // Early exit if voice went IDLE mid-block
        if (voicePhase == VoicePhase::IDLE)
        {
            // Zero remaining samples (buffer is already cleared, but be explicit)
            // Note: the IDLE notification is sent in the release branch above.
            break;
        }
    }

    // --- Sub Boost EQ (Low Shelf at 60Hz) ---
    // Process entire buffer through IIR filter after per-sample loop
    juce::dsp::AudioBlock<float> block(buffer);
    juce::dsp::ProcessContextReplacing<float> context(block);
    subBoostFilter.process(context);
}

juce::AudioProcessorEditor* FATAudioProcessor::createEditor()
{
    return new FATAudioProcessorEditor(*this);
}

void FATAudioProcessor::getStateInformation(juce::MemoryBlock& destData)
{
    auto state = parameters.copyState();

    // Persist non-APVTS wav_path as a property on the ValueTree
    state.setProperty("wav_path", wavPath, nullptr);

    std::unique_ptr<juce::XmlElement> xml(state.createXml());
    copyXmlToBinary(*xml, destData);
}

void FATAudioProcessor::setStateInformation(const void* data, int sizeInBytes)
{
    std::unique_ptr<juce::XmlElement> xmlState(getXmlFromBinary(data, sizeInBytes));

    if (xmlState != nullptr && xmlState->hasTagName(parameters.state.getType()))
    {
        auto restoredTree = juce::ValueTree::fromXml(*xmlState);
        parameters.replaceState(restoredTree);

        // Restore non-APVTS wav_path
        wavPath = parameters.state.getProperty("wav_path", "").toString();

        // Auto-reload sample if path exists
        if (wavPath.isNotEmpty())
        {
            juce::File f(wavPath);
            if (f.existsAsFile())
                loadSample(f);
        }
    }
}

void FATAudioProcessor::loadSample(const juce::File& file)
{
    if (!file.existsAsFile()) return;

    auto* reader = formatManager.createReaderFor(file);
    if (reader == nullptr) return;

    auto numSamples = (int)reader->lengthInSamples;

    // Always store as stereo (required for width processing)
    auto newBuffer = std::make_unique<juce::AudioBuffer<float>>(2, numSamples);

    if (reader->numChannels == 1)
    {
        // Mono: read to channel 0, duplicate to channel 1
        reader->read(newBuffer.get(), 0, numSamples, 0, true, false);
        newBuffer->copyFrom(1, 0, *newBuffer, 0, 0, numSamples);
    }
    else
    {
        // Stereo: read both channels
        reader->read(newBuffer.get(), 0, numSamples, 0, true, true);
    }

    delete reader;

    // Atomic swap — safe for audio thread
    sampleBuffer = std::move(newBuffer);
    sampleLoaded.store(true);
    wavPath = file.getFullPathName();
}

juce::AudioProcessor* JUCE_CALLTYPE createPluginFilter()
{
    return new FATAudioProcessor();
}
