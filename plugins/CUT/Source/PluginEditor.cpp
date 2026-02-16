#include "PluginEditor.h"

CUTAudioProcessorEditor::CUTAudioProcessorEditor(CUTAudioProcessor& p)
    : AudioProcessorEditor(&p), processorRef(p)
{
    setSize(400, 400);
}

CUTAudioProcessorEditor::~CUTAudioProcessorEditor()
{
}

void CUTAudioProcessorEditor::paint(juce::Graphics& g)
{
    // White background (matches creative brief aesthetic)
    g.fillAll(juce::Colours::white);

    g.setColour(juce::Colours::black);
    g.setFont(24.0f);
    g.drawFittedText("CUT", getLocalBounds(), juce::Justification::centred, 1);

    g.setFont(14.0f);
    g.drawFittedText("1 parameter implemented - Stage 1",
                     getLocalBounds().reduced(20).removeFromBottom(30),
                     juce::Justification::centred, 1);
}

void CUTAudioProcessorEditor::resized()
{
    // WebView layout added in Stage 3 (GUI implementation)
}
