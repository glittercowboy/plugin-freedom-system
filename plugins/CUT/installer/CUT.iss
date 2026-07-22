[Setup]
AppName=CUT
AppVersion=1.3.7
AppPublisher=Apollo Rec Plugins
AppPublisherURL=https://github.com/glittercowboy/plugin-freedom-system
DefaultDirName={commonpf64}\Common Files\VST3
DefaultGroupName=Apollo Rec Plugins
OutputDir=output
OutputBaseFilename=CUT-Setup
Compression=lzma2
SolidCompression=yes
WizardStyle=modern
DisableDirPage=yes
DisableReadyPage=no
UninstallDisplayName=CUT by Apollo Rec Plugins
UninstallDisplayIcon={code:GetVST3Dir}\CUT.vst3\Contents\x86_64-win\CUT.vst3

[Languages]
Name: "english"; MessagesFile: "compiler:Default.isl"

[CustomMessages]
english.WelcomeLabel2=This will install CUT v1.3.7 by Apollo Rec Plugins on your computer.%n%nCUT is a one-knob drum bus shaper — overdrive and expander baked into a single CUT knob for punchy, controlled drums.%n%nClick Next to continue.

[Files]
Source: "staging\CUT.vst3\*"; DestDir: "{code:GetVST3Dir}\CUT.vst3"; Flags: recursesubdirs createallsubdirs

[Code]
function GetVST3Dir(Param: String): String;
begin
  Result := ExpandConstant('{commonpf64}\Common Files\VST3');
end;

[Icons]
Name: "{group}\Uninstall CUT"; Filename: "{uninstallexe}"

[Messages]
FinishedLabel=CUT v1.3.7 has been installed.%n%nThe plugin is installed to:%n  C:\Program Files\Common Files\VST3\CUT.vst3%n%nOpen your DAW and rescan VST3 plugins to find CUT.

[UninstallDelete]
Type: filesandordirs; Name: "{commonpf64}\Common Files\VST3\CUT.vst3"
