#include "ScaleIntervalEngine.h"

#include <algorithm>    // std::max, std::min, std::abs
#include <cmath>        // std::pow, std::abs
#include <cstdlib>      // std::abs (integer overload, MSVC safe)

// =============================================================================
// Scale tables — static const, compiled-in, zero runtime allocation
//
// Each inner vector lists semitone offsets from the scale root (0 = root).
// Indices match parameter-spec.md SCALE_TYPE exactly:
//
//   0  Major (Ionian)          7 notes
//   1  Dorian                  7 notes
//   2  Phrygian                7 notes
//   3  Lydian                  7 notes
//   4  Mixolydian              7 notes
//   5  Natural Minor (Aeolian) 7 notes
//   6  Locrian                 7 notes
//   7  Harmonic Minor          7 notes
//   8  Melodic Minor (asc.)    7 notes
//   9  Major Pentatonic        5 notes
//  10  Minor Pentatonic        5 notes
//  11  Blues                   6 notes
//  12  Chromatic              12 notes
// =============================================================================
const std::array<std::vector<int>, 13> ScaleIntervalEngine::kScales = {{
    { 0, 2, 4, 5, 7, 9, 11 },                          //  0  Major (Ionian)
    { 0, 2, 3, 5, 7, 9, 10 },                          //  1  Dorian
    { 0, 1, 3, 5, 7, 8, 10 },                          //  2  Phrygian
    { 0, 2, 4, 6, 7, 9, 11 },                          //  3  Lydian
    { 0, 2, 4, 5, 7, 9, 10 },                          //  4  Mixolydian
    { 0, 2, 3, 5, 7, 8, 10 },                          //  5  Natural Minor (Aeolian)
    { 0, 1, 3, 5, 6, 8, 10 },                          //  6  Locrian
    { 0, 2, 3, 5, 7, 8, 11 },                          //  7  Harmonic Minor
    { 0, 2, 3, 5, 7, 9, 11 },                          //  8  Melodic Minor (ascending)
    { 0, 2, 4, 7, 9 },                                 //  9  Major Pentatonic
    { 0, 3, 5, 7, 10 },                                // 10  Minor Pentatonic
    { 0, 3, 5, 6, 7, 10 },                             // 11  Blues
    { 0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11 }          // 12  Chromatic
}};

// =============================================================================
// computePitchShiftRatio — main API
//
// Verified examples (from plan.md test criteria):
//   C Major, 3rd:   C4 (60)  → E4 (64)   ratio = 2^(4/12)  ≈ 1.2599  ✓
//   A Minor, 5th:   A4 (69)  → E5 (76)   ratio = 2^(7/12)  ≈ 1.4983  ✓
//   Chromatic, 3rd: any note → +4 semi    ratio = 2^(4/12)  ≈ 1.2599  ✓
//   Any scale, Oct: any note → +12 semi   ratio = 2.0                  ✓
// =============================================================================
float ScaleIntervalEngine::computePitchShiftRatio (int detectedMidiNote,
                                                    int rootNote,
                                                    int scaleType,
                                                    int interval) const
{
    // Clamp all inputs to valid ranges (defensive — prevents OOB access)
    detectedMidiNote = std::max (0,   std::min (127, detectedMidiNote));
    rootNote         = std::max (0,   std::min (11,  rootNote));
    scaleType        = std::max (0,   std::min (12,  scaleType));
    interval         = std::max (0,   std::min (3,   interval));

    // -------------------------------------------------------------------------
    // Special case: Octave (interval == 3) — always exactly +12 semitones,
    // scale-independent.  Defined per architecture.md and parameter-spec.md.
    // -------------------------------------------------------------------------
    if (interval == 3)
        return 2.0f;

    // -------------------------------------------------------------------------
    // Special case: Chromatic scale (scaleType == 12) — fixed semitone offsets,
    // no scale snapping.
    //   3rd  = +4  semi  → ratio ≈ 1.2599
    //   5th  = +7  semi  → ratio ≈ 1.4983
    //   6th  = +9  semi  → ratio ≈ 1.4983 (wait, 2^(9/12)≈1.6818)
    // Offsets from architecture.md table: 3rd=4, 5th=7, 6th=9, Octave=12
    // -------------------------------------------------------------------------
    if (scaleType == 12)
    {
        constexpr int chromSemitones[4] = { 4, 7, 9, 12 };   // index 3 handled above
        return std::pow (2.0f, static_cast<float> (chromSemitones[interval]) / 12.0f);
    }

    // -------------------------------------------------------------------------
    // Diatonic path
    // -------------------------------------------------------------------------
    const auto& scale   = kScales[scaleType];
    const int   numDeg  = static_cast<int> (scale.size());

    // Degree offsets per interval:  3rd=+2, 5th=+4, 6th=+5  (Octave handled above)
    constexpr int degreeOffsets[4] = { 2, 4, 5, 7 };

    // Step 2 — snap detected note to nearest scale member
    const int snappedNote = nearestScaleNote (detectedMidiNote, rootNote, scaleType);

    // Step 3 — degree index of the snapped note within its scale instance
    const int degIdx = findDegreeIndex (snappedNote, rootNote, scaleType);

    // Step 4 — target degree
    const int targetDeg = degIdx + degreeOffsets[interval];

    // Step 5 — wrap across octave boundary
    const int octShift   = targetDeg / numDeg;
    const int wrappedDeg = targetDeg % numDeg;

    // Step 6 — target MIDI note
    //   The root of the scale instance that snappedNote belongs to in MIDI space:
    //     rootMidiLocal = snappedNote - scale[degIdx]
    //   (scale[degIdx] is the semitone offset from root, so subtracting it gives
    //    the MIDI note of the root for that octave instance of the scale.)
    const int rootMidiLocal  = snappedNote - scale[degIdx];
    const int targetMidiNote = rootMidiLocal + scale[wrappedDeg] + octShift * 12;

    // Pitch-shift ratio
    const float semitones = static_cast<float> (targetMidiNote - detectedMidiNote);
    return std::pow (2.0f, semitones / 12.0f);
}

// =============================================================================
// nearestScaleNote — find the MIDI note in the scale closest to midiNote
// =============================================================================
int ScaleIntervalEngine::nearestScaleNote (int midiNote, int rootNote, int scaleType) const
{
    const auto& scale = kScales[scaleType];

    int bestNote = midiNote;
    int bestDist = 128;   // impossibly large sentinel

    // Search the 12-semitone "block" containing midiNote plus one either side,
    // so that wrap-around at octave boundaries is handled correctly.
    const int centerBlock = midiNote / 12;

    for (int blk = centerBlock - 1; blk <= centerBlock + 1; ++blk)
    {
        for (const int deg : scale)
        {
            const int candidate = blk * 12 + ((deg + rootNote) % 12);

            // Skip out-of-MIDI-range candidates
            if (candidate < 0 || candidate > 127)
                continue;

            const int dist = std::abs (candidate - midiNote);

            if (dist < bestDist)
            {
                bestDist = dist;
                bestNote = candidate;
            }
        }
    }

    return bestNote;
}

// =============================================================================
// findDegreeIndex — degree index of midiNote within its scale instance
// =============================================================================
int ScaleIntervalEngine::findDegreeIndex (int midiNote, int rootNote, int scaleType) const
{
    const auto& scale = kScales[scaleType];

    // Pitch class relative to root (always in [0, 11])
    const int pc = ((midiNote % 12) - rootNote + 12) % 12;

    // Exact match (expected path after nearestScaleNote())
    for (int i = 0; i < static_cast<int> (scale.size()); ++i)
        if (scale[i] == pc)
            return i;

    // Fallback: nearest degree — defensive path; should not be reached for
    // properly snapped notes, but prevents undefined behaviour if called
    // with an out-of-scale note.
    int bestIdx  = 0;
    int bestDist = 12;

    for (int i = 0; i < static_cast<int> (scale.size()); ++i)
    {
        const int d1   = std::abs (scale[i] - pc);
        const int d2   = 12 - d1;
        const int dist = std::min (d1, d2);

        if (dist < bestDist)
        {
            bestDist = dist;
            bestIdx  = i;
        }
    }

    return bestIdx;
}
