#include "PluginProcessor.h"
#include "PluginEditor.h"

juce::AudioProcessorValueTreeState::ParameterLayout CUTAudioProcessor::createParameterLayout()
{
    juce::AudioProcessorValueTreeState::ParameterLayout layout;

    // CUT - Float parameter (dry/wet blend, 0.0 = fully dry, 1.0 = fully processed)
    layout.add(std::make_unique<juce::AudioParameterFloat>(
        juce::ParameterID { "CUT", 1 },
        "CUT",
        juce::NormalisableRange<float>(0.0f, 1.0f, 0.01f, 1.0f),
        0.5f
    ));

    return layout;
}

CUTAudioProcessor::CUTAudioProcessor()
    : AudioProcessor(BusesProperties()
                        .withInput("Input", juce::AudioChannelSet::stereo(), true)
                        .withOutput("Output", juce::AudioChannelSet::stereo(), true))
    , parameters(*this, nullptr, "Parameters", createParameterLayout())
{
}

CUTAudioProcessor::~CUTAudioProcessor()
{
}

void CUTAudioProcessor::prepareToPlay(double sampleRate, int samplesPerBlock)
{
    // DSP initialization will be added in Stage 2 (DSP implementation)
    juce::ignoreUnused(sampleRate, samplesPerBlock);
}

void CUTAudioProcessor::releaseResources()
{
    // DSP cleanup will be added in Stage 2 (DSP implementation)
}

void CUTAudioProcessor::processBlock(juce::AudioBuffer<float>& buffer, juce::MidiBuffer& midiMessages)
{
    juce::ScopedNoDenormals noDenormals;
    juce::ignoreUnused(midiMessages);

    // Parameter access (for Stage 2 DSP implementation):
    // auto* cutParam = parameters.getRawParameterValue("CUT");
    // float cutValue = cutParam->load();  // Atomic read (real-time safe)
    //
    // CUT = 0.0 -> 100% dry signal
    // CUT = 1.0 -> 100% processed (Overdrive -> Expander chain)
    // Intermediate values: linear crossfade output = (1 - cut) * dry + cut * wet

    // Pass-through for Stage 1 (DSP implementation in Stage 2)
    juce::ignoreUnused(buffer);
}

juce::AudioProcessorEditor* CUTAudioProcessor::createEditor()
{
    return new CUTAudioProcessorEditor(*this);
}

void CUTAudioProcessor::getStateInformation(juce::MemoryBlock& destData)
{
    auto state = parameters.copyState();
    std::unique_ptr<juce::XmlElement> xml(state.createXml());
    copyXmlToBinary(*xml, destData);
}

void CUTAudioProcessor::setStateInformation(const void* data, int sizeInBytes)
{
    std::unique_ptr<juce::XmlElement> xmlState(getXmlFromBinary(data, sizeInBytes));

    if (xmlState != nullptr && xmlState->hasTagName(parameters.state.getType()))
        parameters.replaceState(juce::ValueTree::fromXml(*xmlState));
}

// Factory function
juce::AudioProcessor* JUCE_CALLTYPE createPluginFilter()
{
    return new CUTAudioProcessor();
}
