#include "PhaseVocoder.h"

// =============================================================================
// Constructor
// =============================================================================
PhaseVocoder::PhaseVocoder() = default;

// =============================================================================
// prepare
// =============================================================================
void PhaseVocoder::prepare (double sampleRate, int /*maxBlockSize*/)
{
    sampleRate_ = sampleRate;

    // -------------------------------------------------------------------------
    // Pre-compute Hann analysis/synthesis window.
    // w[i] = 0.5 * (1 − cos(2π·i / (N−1)))
    // Both analysis and synthesis use the same Hann window (WOLA scheme).
    // -------------------------------------------------------------------------
    hannWindow_.resize (kFFTSize);
    for (int i = 0; i < kFFTSize; ++i)
    {
        hannWindow_[i] = 0.5f * (1.0f
            - std::cos (2.0f * juce::MathConstants<float>::pi
                        * static_cast<float> (i)
                        / static_cast<float> (kFFTSize - 1)));
    }

    // -------------------------------------------------------------------------
    // Allocate and clear all working buffers.
    // -------------------------------------------------------------------------
    analysisBuffer_.assign    (kFFTSize,           0.0f);
    synthesisBuffer_.assign   (2 * kFFTSize,       0.0f);
    fftBuffer_.assign         (2 * kFFTSize,       0.0f);
    lastAnalysisPhase_.assign (kFFTSize / 2 + 1,   0.0f);
    synthesisPhase_.assign    (kFFTSize / 2 + 1,   0.0f);

    analysisWritePos_    = 0;
    synthesisReadPos_    = 0;
    samplesSinceLastHop_ = 0;
}

// =============================================================================
// reset
// =============================================================================
void PhaseVocoder::reset()
{
    std::fill (analysisBuffer_.begin(),    analysisBuffer_.end(),    0.0f);
    std::fill (synthesisBuffer_.begin(),   synthesisBuffer_.end(),   0.0f);
    std::fill (fftBuffer_.begin(),         fftBuffer_.end(),         0.0f);
    std::fill (lastAnalysisPhase_.begin(), lastAnalysisPhase_.end(), 0.0f);
    std::fill (synthesisPhase_.begin(),    synthesisPhase_.end(),    0.0f);

    analysisWritePos_    = 0;
    synthesisReadPos_    = 0;
    samplesSinceLastHop_ = 0;
}

// =============================================================================
// setPitchRatio
// =============================================================================
void PhaseVocoder::setPitchRatio (float ratio) noexcept
{
    pitchRatio_ = ratio;
}

// =============================================================================
// process  — sample-by-sample dispatch into analysis ring buffer + OLA readback
// =============================================================================
void PhaseVocoder::process (const float* input, float* output, int numSamples)
{
    const int synthBufLen = 2 * kFFTSize;

    for (int i = 0; i < numSamples; ++i)
    {
        // -----------------------------------------------------------------
        // Write incoming sample into circular analysis ring buffer.
        // -----------------------------------------------------------------
        analysisBuffer_[analysisWritePos_] = input[i];
        analysisWritePos_ = (analysisWritePos_ + 1) % kFFTSize;
        ++samplesSinceLastHop_;

        // -----------------------------------------------------------------
        // Read pitch-shifted sample from the OLA synthesis ring buffer.
        // Clear the slot after reading so future OLA additions start at 0.
        // -----------------------------------------------------------------
        output[i] = synthesisBuffer_[synthesisReadPos_];
        synthesisBuffer_[synthesisReadPos_] = 0.0f;
        synthesisReadPos_ = (synthesisReadPos_ + 1) % synthBufLen;

        // -----------------------------------------------------------------
        // Every kHopSize input samples: run a full analysis+synthesis hop.
        // -----------------------------------------------------------------
        if (samplesSinceLastHop_ >= kHopSize)
        {
            samplesSinceLastHop_ = 0;
            processHop();
        }
    }
}

// =============================================================================
// processHop  — one full STFT analysis → phase-vocoder → synthesis cycle
// =============================================================================
void PhaseVocoder::processHop()
{
    // Number of unique positive-frequency bins (DC through Nyquist inclusive).
    const int   numBins  = kFFTSize / 2 + 1;

    const float twoPi    = 2.0f * juce::MathConstants<float>::pi;
    const float fftFloat = static_cast<float> (kFFTSize);
    const float hopFloat = static_cast<float> (kHopSize);

    // =========================================================================
    // STEP 1 — Extract kFFTSize samples from analysis ring buffer,
    //          apply Hann window, pack as compact-real for JUCE forward FFT.
    //
    //  analysisWritePos_ is the NEXT write position, so the buffer contains:
    //    position  analysisWritePos_                       ← oldest sample
    //    position  (analysisWritePos_ + kFFTSize - 1) % N ← newest sample
    //
    //  Reading (analysisWritePos_ + i) % kFFTSize for i = 0..N-1 yields
    //  samples in chronological order (oldest → newest).
    //
    //  JUCE performRealOnlyForwardTransform expects:
    //    • real samples   packed in fftBuffer_[0 .. N-1]    (compact real)
    //    • scratch zeros  in     fftBuffer_[N .. 2N-1]
    // =========================================================================
    for (int i = 0; i < kFFTSize; ++i)
    {
        const int readIdx  = (analysisWritePos_ + i) % kFFTSize;
        fftBuffer_[i]      = analysisBuffer_[readIdx] * hannWindow_[i];
    }
    std::fill (fftBuffer_.begin() + kFFTSize, fftBuffer_.end(), 0.0f);

    // =========================================================================
    // STEP 2 — Forward real FFT.
    //
    //  After the call:
    //    fftBuffer_[2*k]   = Re{ X[k] }
    //    fftBuffer_[2*k+1] = Im{ X[k] }   for k = 0 .. N-1 (full spectrum)
    // =========================================================================
    fft.performRealOnlyForwardTransform (fftBuffer_.data(), false);

    // =========================================================================
    // STEP 3 — Phase vocoder processing on positive-frequency bins k = 0..N/2.
    // =========================================================================
    for (int k = 0; k < numBins; ++k)
    {
        const float re    = fftBuffer_[2 * k];
        const float im    = fftBuffer_[2 * k + 1];

        const float mag   = std::sqrt (re * re + im * im);
        const float phase = std::atan2 (im, re);

        // Expected phase advance for bin k over one hop period.
        const float expectedDelta = twoPi * static_cast<float> (k) * hopFloat / fftFloat;

        // Deviation of the measured phase from the expected advance.
        float delta = phase - lastAnalysisPhase_[k] - expectedDelta;

        // Wrap delta to the principal range [-π, +π].
        delta -= twoPi * std::round (delta / twoPi);

        // True instantaneous frequency of this bin (radians per sample).
        const float trueFreq = (twoPi * static_cast<float> (k) / fftFloat)
                               + delta / hopFloat;

        // Scale instantaneous frequency by the requested pitch ratio.
        const float scaledFreq = trueFreq * pitchRatio_;

        // Integrate into the synthesis phase accumulator.
        synthesisPhase_[k] += scaledFreq * hopFloat;

        // Wrap synthesis phase to prevent floating-point accumulation overflow
        // over long sessions.  cos/sin are 2π-periodic so this is lossless.
        synthesisPhase_[k] = std::fmod (synthesisPhase_[k], twoPi);

        // Save analysis phase for the deviation calculation in the next hop.
        lastAnalysisPhase_[k] = phase;

        // Reconstruct complex bin from magnitude + new synthesis phase.
        fftBuffer_[2 * k]     = mag * std::cos (synthesisPhase_[k]);
        fftBuffer_[2 * k + 1] = mag * std::sin (synthesisPhase_[k]);
    }

    // Enforce real-valued DC (k=0) and Nyquist (k=N/2) bins.
    // Their imaginary parts must be zero for the iFFT output to be real.
    fftBuffer_[1]              = 0.0f;   // DC imaginary
    fftBuffer_[kFFTSize + 1]   = 0.0f;   // Nyquist imaginary

    // =========================================================================
    // STEP 4 — Mirror negative-frequency bins (Hermitian symmetry).
    //          X[N-k] = conj( X[k] )  for k = 1 .. N/2-1
    //          Required so performRealOnlyInverseTransform yields real output.
    // =========================================================================
    for (int k = 1; k < kFFTSize / 2; ++k)
    {
        fftBuffer_[2 * (kFFTSize - k)]     =  fftBuffer_[2 * k];
        fftBuffer_[2 * (kFFTSize - k) + 1] = -fftBuffer_[2 * k + 1];
    }

    // =========================================================================
    // STEP 5 — Inverse real FFT.
    //
    //  Input:  interleaved complex in fftBuffer_[0 .. 2N-1]
    //  Output: compact real        in fftBuffer_[0 .. N-1]
    //          (JUCE normalises by 1/N internally)
    // =========================================================================
    fft.performRealOnlyInverseTransform (fftBuffer_.data());

    // =========================================================================
    // STEP 6 — Apply synthesis Hann window + normalisation + overlap-add.
    //
    //  Normalisation derivation (WOLA, JUCE 1/N iFFT, 75% Hann overlap):
    //    • JUCE normalises iFFT by 1/N  → round-trip IDFT(DFT(x)) = x
    //    • At each output sample, 4 overlapping analysis·synthesis Hann² frames
    //      contribute; their squared sum is constant ≈ 1.5  (COLA property).
    //    • outputGain = 1 / 1.5 = 2/3 gives unity reconstruction gain.
    //
    //  The OLA write starts at synthesisReadPos_, which is where process()
    //  will read future output samples.  The synthesis buffer length (2*N)
    //  provides enough headroom for 4 overlapping kFFTSize-wide write windows.
    // =========================================================================
    static constexpr float kOutputGain = 2.0f / 3.0f;
    const int synthBufLen = 2 * kFFTSize;

    for (int i = 0; i < kFFTSize; ++i)
    {
        const float synthSample = fftBuffer_[i] * hannWindow_[i] * kOutputGain;
        const int   writeIdx    = (synthesisReadPos_ + i) % synthBufLen;
        synthesisBuffer_[writeIdx] += synthSample;
    }
}
