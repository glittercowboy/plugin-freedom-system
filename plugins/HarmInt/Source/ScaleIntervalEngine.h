#pragma once

#include <array>
#include <vector>
#include <cmath>

// =============================================================================
// ScaleIntervalEngine
//
// Music-theory core of HarmInt:
//   Given a detected MIDI note, root key, active scale, and diatonic interval,
//   computes the pitch-shift ratio for the harmony voice.
//
// Algorithm steps:
//   1. Build static scale tables (13 scales, compiled-in, zero runtime alloc)
//   2. Snap input note to nearest scale degree
//   3. Find degree index of the snapped note
//   4. Add diatonic interval offset  (3rd=+2, 5th=+4, 6th=+5, Octave=+12)
//   5. Wrap degree across octave boundary
//   6. Return ratio = 2^(semitones / 12)
//
// Real-time safe:
//   • All scale data is static const — zero allocation, zero runtime cost
//   • computePitchShiftRatio() is a pure function; no mutable state
// =============================================================================
class ScaleIntervalEngine
{
public:
    ScaleIntervalEngine() = default;

    // -------------------------------------------------------------------------
    // Main API
    // -------------------------------------------------------------------------

    /** Compute the pitch-shift ratio for the harmony voice.
        @param detectedMidiNote  MIDI note from YIN detector (0–127)
        @param rootNote          Scale root, 0–11  (C=0, C#=1, … B=11)
        @param scaleType         Scale index, 0–12 (see kScales below)
        @param interval          Interval index, 0–3 (3rd/5th/6th/Octave)
        @return                  Pitch-shift ratio  (1.0 = unison, 2.0 = octave up)

        Caller responsibility: when YinPitchDetector::isVoiced == false,
        skip this call and pass 1.0f directly to the Phase Vocoder.
    */
    float computePitchShiftRatio (int detectedMidiNote,
                                  int rootNote,
                                  int scaleType,
                                  int interval) const;

private:
    // -------------------------------------------------------------------------
    // Scale tables — 13 scales, semitone offsets from root (0-indexed)
    // Matches parameter-spec.md SCALE_TYPE indices exactly
    // -------------------------------------------------------------------------
    static const std::array<std::vector<int>, 13> kScales;

    // -------------------------------------------------------------------------
    // Helpers
    // -------------------------------------------------------------------------

    /** Return the nearest in-scale MIDI note to midiNote. */
    int nearestScaleNote (int midiNote, int rootNote, int scaleType) const;

    /** Return the degree index [0, scaleSize) of midiNote within its scale instance.
        Assumes midiNote has already been snapped via nearestScaleNote(). */
    int findDegreeIndex (int midiNote, int rootNote, int scaleType) const;
};
