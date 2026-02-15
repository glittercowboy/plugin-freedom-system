#include "PluginEditor.h"

VocalFlowAudioProcessorEditor::VocalFlowAudioProcessorEditor(VocalFlowAudioProcessor& p)
    : AudioProcessorEditor(&p), processorRef(p)
{
    setSize(600, 400);
}

VocalFlowAudioProcessorEditor::~VocalFlowAudioProcessorEditor()
{
}

void VocalFlowAudioProcessorEditor::paint(juce::Graphics& g)
{
    g.fillAll(getLookAndFeel().findColour(juce::ResizableWindow::backgroundColourId));

    g.setColour(juce::Colours::white);
    g.setFont(24.0f);
    g.drawFittedText("VocalFlow - Stage 1",
                     getLocalBounds(),
                     juce::Justification::centred, 1);

    g.setFont(14.0f);
    g.drawFittedText("4 parameters implemented: SMOOTHE | UPCOMP | DRIVE | ROOM",
                     getLocalBounds().reduced(20).removeFromBottom(30),
                     juce::Justification::centred, 1);
}

void VocalFlowAudioProcessorEditor::resized()
{
    // WebView layout will be added in Stage 3 (GUI Agent)
}
