# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.0.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [1.3.2] - 2026-05-31

### Fixed
- **Dark/light mode preference now persists reliably across all sessions and new projects.**
  - Root cause: `darkMode` was only saved to a global prefs JSON file, never to the DAW project state. If the WebView's `getDarkMode` call happened before the prefs file was read, or if state was restored from a project that predated the prefs, the UI defaulted to light mode regardless of the user's last preference.
  - Fix: `darkMode` is now saved in `getStateInformation` alongside `wav_path`, so it travels with every project. On `setStateInformation`, it restores from project state, updates global prefs (so new projects inherit the last-used setting), and fires `onDarkModeRestored` callback to push the value to the WebView immediately.
  - `applyDarkMode()` exposed as `window.applyDarkMode` so C++ can call it after state restore, eliminating the timing race between project load and WebView initialization.

## [1.3.1] - 2026-05-31

### Added
- **Light/Dark mode toggle:** Pill-style toggle switch in the bottom-right footer. Switches between the existing light gray aesthetic and a muted dark gray theme that matches FAT's industrial character.
- **Persistent theme preference:** Dark mode state is saved to the DAW project/session via `getStateInformation`/`setStateInformation` (same mechanism as the loaded sample path). The plugin restores your chosen theme on every open — no re-clicking required.

## [1.3.0] - 2026-05-22

### Added
- **Complete UI redesign:** Replaced dark neon-green theme with clean light/grey minimal aesthetic matching the v1.3.0 design spec. Plugin shell is now 700×340px (was 700×530px).
- **Preset system (8 presets):** Functional dropdown in the header — Classic 808, Dilla Sub, Spinz 808, Dirty South, Trap Boom, Smooth Sub, Gritty Low, Punchy Click. Each preset restores knob values (Attack/Release/Tone/Sub Boost/Width) and auto-loads a bundled placeholder WAV sample. Samples are embedded in BinaryData and swappable before packaging.
- **Load Sample button:** Moved from waveform area to status bar; launches file chooser for custom WAV loading (overrides active preset).
- **Status bar:** Shows STEREO • 44.1kHz indicators, active sample name, and version label.

### Removed
- **Waveform display:** Removed entirely per redesign. Peak computation code preserved in processor for future re-use.

## [1.2.0] - 2026-04-16

### Added
- **Allpass stereo decorrelation:** Width knob now uses a 6-stage cascaded allpass filter on the right channel (tuned at 200, 560, 1400, 3500, 8750, 21875 Hz) to synthesize psychoacoustic stereo width from any source — including mono samples. Identical to the approach used by high-end wideners (Ozone Imager). Mono downmix remains clean. Previous M/S approach produced zero side signal for mono samples and had no audible effect.

### Fixed
- **Click on retrigger:** Root cause — de-click was adding a scaled `amp` value to the new voice's envelope but the sample data being read was already from position 0 of the new note (playback position had reset). The fade tail was computed on the wrong audio. Fix: capture `declickPlaybackPosition` and `declickPlaybackRate` at retrigger, then independently read and fade out the previous voice's audio data in the per-sample loop. De-click window also increased from 128 → 512 samples (~12ms) for smoother crossfade at FL Studio's scheduling granularity.
- **ACTIVE indicator removed:** No cross-DAW standard API exists to query channel mute/active state. Removed indicator from UI and all associated C++ callbacks (`onActiveStateChanged`).

## [1.1.2] - 2026-04-16

### Fixed
- **File chooser extremely slow to open:** Root cause — starting directory was set to `userHomeDirectory` (`~`), which macOS must fully enumerate before the dialog renders. Fix: pass `juce::File{}` (empty/invalid file) so the OS uses its own last-remembered location per-app — fast, zero enumeration cost, and remembers the user's last-navigated folder automatically.

## [1.1.1] - 2026-03-30

### Fixed
- **Release ignored for note length:** Root cause — note-off for a *previous* note was killing the *current* note in legato/sequenced playback. The MIDI loop processed all note-offs regardless of which note was active. Fix: track `activeNoteNumber`; note-offs for any note other than the active one are silently ignored. Release now fires correctly when the held note ends.
- **Click on retrigger:** Increased de-click window from 64 to 128 samples (~3ms) for smoother crossfade. Also fixed `declickStartAmp` not being reset to 0 when voice was idle, which could corrupt the fade tail on first note.

## [1.1.0] - 2026-03-28

### Fixed
- **Width not working:** Missing `sliderDragStarted()` / `sliderDragEnded()` calls on knob mousedown/mouseup prevented the JUCE WebSliderParameterAttachment from committing gesture values to the processor. All knob drag handlers now bracket with proper drag begin/end calls.
- **Click on key press:** Added 64-sample (~1.5ms) linear de-click fade when a new note triggers while the voice is already active. Prevents the abrupt amplitude jump that caused the audible click on retrigger.
- **Waveform not showing:** `onSampleLoaded` only updated the filename label — no waveform data was sent to the UI. Fixed by computing 300-point peak envelope in C++ after sample load, passing it as a JSON array via `evaluateJavascript` to `window.drawWaveform()`. Waveform now displays as a filled mirrored envelope.
- **Release default too short:** Changed default release from 50ms to 300ms so the release effect is immediately audible without manual adjustment.

### Changed
- Waveform display now shows a filled mirrored peak envelope (above and below center line) for a more realistic waveform appearance.

## [1.0.0] - 2026-03-20

### Added
- WAV sample loader with mono-to-stereo conversion
- Monophonic MIDI-triggered playback with pitch shifting (C3 root)
- Linear attack/release (AR) amplitude envelope
- Stereo width control via mid-side processing (-1 mono to +1 wide)
- Harmonic distortion via tanh soft-clip waveshaping
- Sub boost low-shelf EQ at 60 Hz (0-12 dB)
- WebView GUI with rotary knobs, waveform display, and ACTIVE indicator
- State persistence including wav_path auto-reload
- VST3 and AU plugin formats
