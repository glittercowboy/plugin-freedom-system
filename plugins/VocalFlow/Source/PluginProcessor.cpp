#include "PluginProcessor.h"
#include "PluginEditor.h"

//==============================================================================
// Parameter Layout
//==============================================================================

juce::AudioProcessorValueTreeState::ParameterLayout VocalFlowAudioProcessor::createParameterLayout()
{
    std::vector<std::unique_ptr<juce::RangedAudioParameter>> params;

    // Helper: all four VocalFlow parameters share the same range (0.0-1.0, linear, step 0.01)
    auto addMacroParam = [&](const char* id, const char* name, float defaultVal)
    {
        params.push_back(std::make_unique<juce::AudioParameterFloat>(
            juce::ParameterID { id, 1 },                              // JUCE 8 ParameterID format
            name,
            juce::NormalisableRange<float>(0.0f, 1.0f, 0.01f, 1.0f), // min, max, step, skew (linear)
            defaultVal
        ));
    };

    // SMOOTHE — Dynamic resonance suppressor macro (0.0 = bypassed, 1.0 = maximum correction)
    addMacroParam("SMOOTHE", "Smoothe",     0.3f);

    // UPCOMP — Upward compression macro (controls threshold, ratio, and makeup gain)
    addMacroParam("UPCOMP",  "Upward Comp", 0.3f);

    // DRIVE — Output gain + soft harmonic saturation (0.5 = unity gain)
    addMacroParam("DRIVE",   "Drive",       0.5f);

    // ROOM — Natural room reverb macro (0.0 = fully dry)
    addMacroParam("ROOM",    "Room",        0.2f);

    return { params.begin(), params.end() };
}

//==============================================================================
// Constructor / Destructor
//==============================================================================

VocalFlowAudioProcessor::VocalFlowAudioProcessor()
    : AudioProcessor(BusesProperties()
                        .withInput("Input",   juce::AudioChannelSet::stereo(), true)
                        .withOutput("Output", juce::AudioChannelSet::stereo(), true))
    , parameters(*this, nullptr, "Parameters", createParameterLayout())
{
}

VocalFlowAudioProcessor::~VocalFlowAudioProcessor()
{
}

//==============================================================================
// Preparation & Cleanup
//==============================================================================

void VocalFlowAudioProcessor::prepareToPlay(double sampleRate, int samplesPerBlock)
{
    // DSP initialization will be added in Stage 3 (DSP Agent)
    juce::ignoreUnused(sampleRate, samplesPerBlock);
}

void VocalFlowAudioProcessor::releaseResources()
{
    // DSP cleanup will be added in Stage 3 (DSP Agent)
}

//==============================================================================
// Audio Processing (pass-through stub for Stage 1)
//==============================================================================

void VocalFlowAudioProcessor::processBlock(juce::AudioBuffer<float>& buffer,
                                            juce::MidiBuffer& midiMessages)
{
    juce::ScopedNoDenormals noDenormals;
    juce::ignoreUnused(midiMessages);

    // Stage 1 pass-through: audio passes unchanged.
    // DSP implementation (Smoothe → UpComp → Drive → Room) added in Stage 3.
    //
    // Parameter access pattern for Stage 3 DSP:
    //   auto* smoothePtr = parameters.getRawParameterValue("SMOOTHE");
    //   float smootheVal = smoothePtr->load();  // Atomic read (real-time safe)
    //
    //   auto* upcompPtr  = parameters.getRawParameterValue("UPCOMP");
    //   float upcompVal  = upcompPtr->load();
    //
    //   auto* drivePtr   = parameters.getRawParameterValue("DRIVE");
    //   float driveVal   = drivePtr->load();
    //
    //   auto* roomPtr    = parameters.getRawParameterValue("ROOM");
    //   float roomVal    = roomPtr->load();
}

//==============================================================================
// Editor
//==============================================================================

juce::AudioProcessorEditor* VocalFlowAudioProcessor::createEditor()
{
    return new VocalFlowAudioProcessorEditor(*this);
}

//==============================================================================
// State Management (DAW preset save/load)
//==============================================================================

void VocalFlowAudioProcessor::getStateInformation(juce::MemoryBlock& destData)
{
    auto state = parameters.copyState();
    std::unique_ptr<juce::XmlElement> xml(state.createXml());
    copyXmlToBinary(*xml, destData);
}

void VocalFlowAudioProcessor::setStateInformation(const void* data, int sizeInBytes)
{
    std::unique_ptr<juce::XmlElement> xmlState(getXmlFromBinary(data, sizeInBytes));

    if (xmlState != nullptr && xmlState->hasTagName(parameters.state.getType()))
        parameters.replaceState(juce::ValueTree::fromXml(*xmlState));
}

//==============================================================================
// Factory Function
//==============================================================================

juce::AudioProcessor* JUCE_CALLTYPE createPluginFilter()
{
    return new VocalFlowAudioProcessor();
}
