# Touch-aware autocorrect

Status: built on branch `touch-aware-autocorrect`, not merged. Approved to build and try on the phone by the owner, 2026-12-26.

## Why
Autocorrect knew which keys are neighbours but treated them all alike, never saw where the finger landed, and almost never fixed a word with two slips.

## What
- The keyboard keeps, in memory only, where the finger landed for the letters of the word being typed (after tap correction). It is dropped when the word ends, on delete, and is never saved or logged.
- `Autocorrector.correction(for:neighbors:personal:taps:)` takes optional `TapEvidence`. With it: a neighbouring key costs `0.25 + 1.5 × distance` (distance in key widths and row heights, so a tap near the edge costs little), up to two neighbour-key slips are tried for words of 4 to 15 letters, and a correction must beat the next best word by 1.0 (two slips: 2.0, and each tap within 0.9 of the other key) or the word is left alone.
- Words in My words, contacts and personal typo fixes win first, and correctly spelled words are never changed. Without tap positions (VoiceOver, saved text, swipes) nothing changes.

## Numbers (simulated taps, 4,900 common words, seeded, not tuned on the owner's taps)
See the thread report. Constants are `Autocorrector.touch*` and `twoSlip*`.

## Open
Needs a real phone to judge feel. If wrong corrections show up, raise `touchConfidence`.
