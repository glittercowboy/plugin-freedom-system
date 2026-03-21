# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.0.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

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
