#pragma once

#include <JuceHeader.h>
#include <vector>
#include <cmath>

/**
 * @class PhaseVocoder
 * @brief STFT-based monophonic pitch shifter using Weighted Overlap-Add (WOLA).
 *
 * Algorithm:
 *   Analysis  : Hann window → forward FFT → polar form → instantaneous frequency
 *   Vocoder   : Scale instantaneous frequencies by pitchRatio, integrate synthesis phase
 *   Synthesis : Reconstruct complex bins → iFFT → Hann window → 75% OLA
 *
 * Configuration:
 *   FFT size    : 2048  (order 11)
 *   Hop size    : 512   (75% overlap, 4× overlap factor)
 *   Latency     : ~1536 samples  (~32 ms @ 48 kHz)
 *
 * Normalisation:
 *   JUCE's performRealOnlyInverseTransform normalises by 1/N, so the
 *   IDFT(DFT(x)) round-trip is identity.  For 75% Hann WOLA the sum of
 *   squared analysis × synthesis windows over 4 overlapping frames ≈ 1.5,
 *   so outputGain = 2/3 produces unity reconstruction gain.
 *
 * Real-time safe:
 *   All buffers are allocated once in prepare().  Zero heap allocation in
 *   process() or processHop().  No locks, file I/O, or exceptions.
 */
class PhaseVocoder
{
public:
    PhaseVocoder();

    // -------------------------------------------------------------------------
    // Lifecycle
    // -------------------------------------------------------------------------

    /** Prepare for playback.
        Must be called before the first process() call and whenever the sample
        rate or maximum block size changes.  Safe to call multiple times. */
    void prepare (double sampleRate, int maxBlockSize);

    /** Reset all internal state (ring buffers, phase accumulators).
        Safe to call from the audio thread. */
    void reset();

    // -------------------------------------------------------------------------
    // Processing
    // -------------------------------------------------------------------------

    /** Set the pitch-shift ratio.
        1.0 = unison, 2.0 = octave up, 0.5 = octave down.
        Safe to call from the audio thread at any time (no lock required). */
    void setPitchRatio (float ratio) noexcept;

    /** Process one block of audio.
        @param input      Source samples (read-only).  Typically channel 0 of the
                          guitar input buffer.
        @param output     Destination for the pitch-shifted signal.
        @param numSamples Number of samples to process.
        Input and output must NOT alias (in-place processing not supported). */
    void process (const float* input, float* output, int numSamples);

private:
    // -------------------------------------------------------------------------
    // Compile-time constants (validated against Laroche & Dolson 1999,
    // Zölzer DAFX ch. 7, and Meier et al. 2023 for 44.1 / 48 kHz guitar use)
    // -------------------------------------------------------------------------
    static constexpr int kFFTOrder = 11;
    static constexpr int kFFTSize  = 1 << kFFTOrder;   ///< 2048 samples
    static constexpr int kHopSize  = kFFTSize / 4;      ///< 512  samples (75% overlap)

    // -------------------------------------------------------------------------
    // JUCE FFT  — constructed with ORDER (11), NOT size
    // -------------------------------------------------------------------------
    juce::dsp::FFT fft { kFFTOrder };

    // -------------------------------------------------------------------------
    // Runtime state (allocated in prepare(), cleared in reset())
    // -------------------------------------------------------------------------
    double sampleRate_ { 44100.0 };
    float  pitchRatio_ { 1.0f };

    /** Pre-computed Hann window of length kFFTSize. */
    std::vector<float> hannWindow_;

    /** Circular analysis ring buffer, length kFFTSize. */
    std::vector<float> analysisBuffer_;
    int analysisWritePos_    { 0 };  ///< Next write position in analysisBuffer_
    int samplesSinceLastHop_ { 0 };  ///< Counts input samples toward next hop

    /** Overlap-add synthesis output buffer, length 2*kFFTSize.
        Sized at 2× to give clearance for 4 overlapping write heads. */
    std::vector<float> synthesisBuffer_;
    int synthesisReadPos_ { 0 };     ///< Current read position in synthesisBuffer_

    /** FFT workspace, length 2*kFFTSize.
        Forward FFT input: compact real in [0..N-1], scratch zeros in [N..2N-1].
        After forward FFT: interleaved complex [re0,im0,re1,im1,…] in [0..2N-1].
        Inverse FFT output: compact real in [0..N-1].                          */
    std::vector<float> fftBuffer_;

    /** Analysis phase saved from the previous hop, length kFFTSize/2+1 bins. */
    std::vector<float> lastAnalysisPhase_;

    /** Accumulated synthesis phase, length kFFTSize/2+1 bins. */
    std::vector<float> synthesisPhase_;

    // -------------------------------------------------------------------------
    // Internal
    // -------------------------------------------------------------------------

    /** Run one full analysis → phase-vocoder → synthesis hop.
        Called automatically every kHopSize samples from process(). */
    void processHop();

    JUCE_DECLARE_NON_COPYABLE_WITH_LEAK_DETECTOR (PhaseVocoder)
};
