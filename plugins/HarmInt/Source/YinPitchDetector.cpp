#include "YinPitchDetector.h"

#include <algorithm>   // std::fill, std::max, std::min
#include <cmath>       // std::log2, std::round, std::abs, std::pow
#include <cstdlib>     // std::abs (integer overload on MSVC)
#include <limits>      // std::numeric_limits

// =============================================================================
// Constructor — pre-allocate all buffers so process() never heap-allocates
// =============================================================================
YinPitchDetector::YinPitchDetector()
{
    ringBuffer_.assign (kWindowSize,     0.0f);
    frame_     .assign (kWindowSize,     0.0f);
    cmndf_     .assign (kWindowSize / 2, 0.0f);
    samplesUntilNextHop_ = kHopSize;
}

// =============================================================================
// prepare — call once per prepareToPlay()
// =============================================================================
void YinPitchDetector::prepare (double sampleRate)
{
    sampleRate_ = sampleRate;
    reset();
}

// =============================================================================
// reset — clear state; safe to call on audio thread
// =============================================================================
void YinPitchDetector::reset()
{
    std::fill (ringBuffer_.begin(), ringBuffer_.end(), 0.0f);
    std::fill (frame_.begin(),      frame_.end(),      0.0f);
    std::fill (cmndf_.begin(),      cmndf_.end(),      0.0f);

    writePos_            = 0;
    samplesUntilNextHop_ = kHopSize;
    lastResult_          = {};
}

// =============================================================================
// process — push samples, trigger analysis at each hop boundary
// =============================================================================
PitchResult YinPitchDetector::process (const float* samples, int numSamples)
{
    for (int i = 0; i < numSamples; ++i)
    {
        ringBuffer_[writePos_] = samples[i];
        writePos_ = (writePos_ + 1) % kWindowSize;

        --samplesUntilNextHop_;

        if (samplesUntilNextHop_ <= 0)
        {
            samplesUntilNextHop_ = kHopSize;
            lastResult_          = analyzeFrame();
        }
    }

    return lastResult_;
}

// =============================================================================
// analyzeFrame — full YIN pipeline on the last kWindowSize samples
// =============================================================================
PitchResult YinPitchDetector::analyzeFrame() const
{
    const int halfSize = kWindowSize / 2;

    // -------------------------------------------------------------------------
    // Extract frame in chronological order from ring buffer.
    // writePos_ is the next-write slot, which is also the oldest unread sample.
    // -------------------------------------------------------------------------
    for (int i = 0; i < kWindowSize; ++i)
        frame_[i] = ringBuffer_[(writePos_ + i) % kWindowSize];

    // -------------------------------------------------------------------------
    // Steps 1 + 2 combined:
    //   Difference function:  d[τ] = Σ_{t=0}^{W-τ-1} (x[t] - x[t+τ])²
    //   CMNDF:                d'[0] = 1
    //                         d'[τ] = d[τ] / ( (1/τ) · Σ_{j=1}^{τ} d[j] )
    //                               = d[τ] · τ / runningSum
    // -------------------------------------------------------------------------
    cmndf_[0] = 1.0f;
    float runningSum = 0.0f;

    for (int tau = 1; tau < halfSize; ++tau)
    {
        // Difference function — direct O(W) inner loop per tau
        float d = 0.0f;
        const int limit = kWindowSize - tau;

        for (int t = 0; t < limit; ++t)
        {
            const float diff = frame_[t] - frame_[t + tau];
            d += diff * diff;
        }

        // Accumulate denominator for CMNDF (running sum of d[1..tau])
        runningSum += d;

        // CMNDF normalisation — guard against silence (all-zero input)
        cmndf_[tau] = (runningSum > 0.0f)
                    ? (d * static_cast<float> (tau) / runningSum)
                    : 1.0f;   // 1.0 = "no confidence" for all-zero frames
    }

    // -------------------------------------------------------------------------
    // Step 3 — find first τ where CMNDF dips below threshold,
    //           then walk forward to the true local minimum
    // -------------------------------------------------------------------------
    int tauEstimate = -1;

    for (int tau = 2; tau < halfSize; ++tau)
    {
        if (cmndf_[tau] < kThreshold)
        {
            // Walk toward the actual valley (in case we entered on a slope)
            while (tau + 1 < halfSize && cmndf_[tau + 1] < cmndf_[tau])
                ++tau;

            tauEstimate = tau;
            break;
        }
    }

    // No minimum below threshold → unvoiced (silence or noise)
    if (tauEstimate < 0)
        return { 0.0f, 0, false };

    // -------------------------------------------------------------------------
    // Step 4 — sub-sample accuracy via parabolic interpolation
    // -------------------------------------------------------------------------
    const float tauPrecise = std::max (1.0f, parabolicInterpolation (cmndf_, tauEstimate));

    // -------------------------------------------------------------------------
    // Step 5 — period → frequency → MIDI note
    // -------------------------------------------------------------------------
    const float frequency = static_cast<float> (sampleRate_) / tauPrecise;

    // Constrain to practical guitar pitch range (50–2000 Hz)
    if (frequency < 50.0f || frequency > 2000.0f)
        return { 0.0f, 0, false };

    // MIDI note: A4 = 440 Hz = note 69
    const int rawMidi   = static_cast<int> (std::round (
        69.0f + 12.0f * std::log2 (frequency / 440.0f)));

    const int midiNote  = std::max (0, std::min (127, rawMidi));

    return { frequency, midiNote, true };
}

// =============================================================================
// parabolicInterpolation (static)
// de Cheveigné & Kawahara (2002) eq. 6:
//   τ* = τ + (d[τ-1] - d[τ+1]) / (2 · (d[τ-1] - 2·d[τ] + d[τ+1]))
// =============================================================================
float YinPitchDetector::parabolicInterpolation (const std::vector<float>& cmndf,
                                                 int tau)
{
    // Bounds guard — return integer estimate if at edge of buffer
    if (tau <= 0 || tau >= static_cast<int> (cmndf.size()) - 1)
        return static_cast<float> (tau);

    const float s0 = cmndf[tau - 1];
    const float s1 = cmndf[tau];
    const float s2 = cmndf[tau + 1];

    // Denominator of vertex formula
    const float denom = s0 - 2.0f * s1 + s2;

    // Degenerate case: three collinear points — return integer estimate
    if (std::abs (denom) < 1.0e-10f)
        return static_cast<float> (tau);

    // Parabola vertex (refined tau)
    return static_cast<float> (tau) + (s0 - s2) / (2.0f * denom);
}
