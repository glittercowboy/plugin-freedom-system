#pragma once

#include <vector>
#include <cmath>

// =============================================================================
// PitchResult — output of one YIN analysis hop
// =============================================================================
struct PitchResult
{
    float frequency { 0.0f };   ///< Detected fundamental frequency in Hz (0 = unvoiced)
    int   midiNote  { 0 };      ///< MIDI note number 0–127 (0 when unvoiced)
    bool  isVoiced  { false };  ///< true = confident pitch detection, false = silence/noise
};

// =============================================================================
// YinPitchDetector
//
// Time-domain monophonic pitch estimator based on the YIN algorithm:
//   de Cheveigné & Kawahara (2002), JASA 111(4), pp. 1917–1930
//
// Validated parameters (Meier et al. 2023 — 44100 Hz / 512-sample hop):
//   Window  : 2048 samples
//   Hop     : 512  samples  (~11.6 ms @ 44100 Hz)
//   Threshold: 0.10          (VR=0.979, VFA=0.017)
//
// Real-time safe:
//   • All buffers allocated once in the constructor / prepare()
//   • process() and analyzeFrame() perform ZERO heap allocation
//   • No locks, no file I/O, no exceptions
// =============================================================================
class YinPitchDetector
{
public:
    YinPitchDetector();

    /** Call once before the first processBlock.  Safe to call multiple times. */
    void prepare (double sampleRate);

    /** Clear all ring-buffer and analysis state (safe to call from audio thread). */
    void reset();

    /** Push numSamples into the ring buffer.
        Runs a full YIN analysis every kHopSize samples.
        Returns the most-recent PitchResult (updated ~every 11.6 ms @ 44100 Hz). */
    PitchResult process (const float* samples, int numSamples);

private:
    // -------------------------------------------------------------------------
    // Algorithm constants  (validated — do NOT change without re-validating)
    // -------------------------------------------------------------------------
    static constexpr int   kWindowSize = 2048;   ///< YIN analysis window (samples)
    static constexpr int   kHopSize    = 512;    ///< Pitch update rate  (samples)
    static constexpr float kThreshold  = 0.10f;  ///< CMNDF confidence threshold

    // -------------------------------------------------------------------------
    // State
    // -------------------------------------------------------------------------
    double sampleRate_ { 44100.0 };

    std::vector<float> ringBuffer_;           ///< Circular input buffer  (kWindowSize)
    mutable std::vector<float> frame_;        ///< Linearised analysis frame (kWindowSize)
    mutable std::vector<float> cmndf_;        ///< CMNDF output (kWindowSize / 2)

    int writePos_            { 0 };
    int samplesUntilNextHop_ { kHopSize };

    PitchResult lastResult_;

    // -------------------------------------------------------------------------
    // Internal helpers
    // -------------------------------------------------------------------------
    /** Run a full YIN analysis on the current ring-buffer contents. */
    PitchResult analyzeFrame() const;

    /** Refine an integer tau estimate using parabolic interpolation.
        Formula from de Cheveigné & Kawahara (2002), eq. 6:
          tau* = tau + (cmndf[tau-1] - cmndf[tau+1]) / (2 * (cmndf[tau-1] - 2*cmndf[tau] + cmndf[tau+1]))
    */
    static float parabolicInterpolation (const std::vector<float>& cmndf, int tauEstimate);
};
