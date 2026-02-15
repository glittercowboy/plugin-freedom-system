# VocalFlow - Creative Brief

## Overview

**Type:** Audio Effect
**Core Concept:** A 4-module vocal processing chain where every control is a single macro knob — designed for fast, confident decisions during tracking and comping.
**Status:** 💡 Ideated
**Created:** 2026-02-14

## Vision

VocalFlow is a streamlined vocal suite built around a single philosophy: one knob per module, each one intelligent enough to do the right thing on its own. There are no sub-menus, no ratio/attack/release combos to dial in — just four controls that cover the full vocal treatment workflow in the order that makes acoustic sense.

The target user is someone in the middle of a session who needs to hear a vocal clearly and quickly. VocalFlow is the plugin you reach for when you want to focus on performance, not processing.

All four modules are designed for vocal material specifically, with default behaviors and response curves tuned to the frequency and dynamic characteristics of the human voice.

## Signal Chain Order

Processing flows in this order (most logical for vocal treatment):

1. **Smoothe** — Dynamic resonance suppression (soothe-style)
2. **Upward Comp** — Upward compression for consistency
3. **Drive** — Output gain with soft harmonic drive
4. **Room** — Natural room reverb

## Parameters

| Parameter | Range | Default | Description |
|-----------|-------|---------|-------------|
| smoothe | 0.0 – 1.0 | 0.3 | Macro: blends depth of suppression + detector sensitivity + response speed. At 0 = bypassed, at 1 = heavy correction. |
| upComp | 0.0 – 1.0 | 0.3 | Macro: upward compression amount for vocal consistency. Blends threshold position + ratio + makeup gain. Quiet phrases come up to match loud ones. |
| drive | 0.0 – 1.0 | 0.5 | Output trim with soft harmonic drive character. Lower half = clean trim, upper half = subtle saturation warmth. |
| room | 0.0 – 1.0 | 0.2 | Natural room reverb macro. Blends pre-delay + room size + wet/dry. Ranges from barely-there air to clear small room. |

## UI Concept

**Layout:** Four knobs in a horizontal row, left to right in signal chain order
**Visual Style:** Clean, minimal — fast to read at a glance during a session
**Key Elements:** Large labeled knobs, simple signal-chain left-to-right layout

## Use Cases

- Quick vocal treatment during tracking or comping sessions
- Scratch vocal chain that sounds good immediately
- Live or studio quick-print workflow
- Any context where speed matters more than deep customization

## Inspirations

- iZotope Nectar (vocal suite concept)
- Soothe2 by oeksound (dynamic resonance suppression behavior)
- UAD 610 (soft drive character)
- Plugin Alliance bx_opto (upward compression for vocal consistency)

## Technical Notes

- **Smoothe module:** Dynamic EQ with spectral analysis — detect and attenuate resonant/harsh peaks using a bank of dynamic notch filters. The macro controls suppression depth (0–12 dB range), detector sensitivity (threshold), and time constants (attack/release) simultaneously via a single normalized value. Frequency detection weighted toward vocal problem areas (1–8 kHz harshness, 200–400 Hz muddiness).
- **Upward Comp module:** Upward compression (expand-below threshold). The macro drives a single algorithm: as the knob increases, the threshold lowers, ratio increases, and makeup gain adjusts automatically to keep perceived loudness consistent. Target: gentle at low values (~1.2:1), moderate at high values (~2.5:1).
- **Drive module:** Clean gain for lower half of knob range (0–0.5), soft-knee saturation/waveshaping introduced above 0.5. Harmonic character should be warm (even-order harmonics dominant), not harsh.
- **Room module:** Simple algorithmic reverb. Macro controls wet/dry mix, pre-delay (0–20 ms), and decay time (0.3–1.2 s) together. Character: natural small room, not lush/washy. Tuned for vocals — focused early reflections, fast decay.

## Next Steps

- [ ] Create UI mockup (`/dream VocalFlow` → option 3)
- [ ] Start implementation (`/plan VocalFlow` then `/implement VocalFlow`)
