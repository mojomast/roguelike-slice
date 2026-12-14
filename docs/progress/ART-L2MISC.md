# ART-L2MISC progress note

## Done

- Added `assets/level2/extras/build_misc.py`, a deterministic Python-stdlib pixel
  renderer with fixed seed `21207` and no network/external asset dependency.
- Rendered the five bespoke Level 2 "Iron Lattice" misc assets:
  - `boss_gatekeeper_core.png` — 318x53, six 53x53 pulse frames, vertical
    cyan/amber core in a riveted gunmetal shutter iris.
  - `boss_dreadnought_core.png` — 318x53, six 53x53 pulse frames, circular
    amber/white reactor with cyan containment ring and rotating vent spokes.
  - `hit_flash.png` — 64x64, one frame, amber/white eight-point hard-surface
    impact flash with steel fragments.
  - `capsule.png` — 96x32, two 48x32 blink frames, armoured pickup capsule with
    hazard chevrons, rivets and a glowing power cell.
  - `bullet_enemy_needle.png` — 32x8, one frame, continuous right-pointing
    amber/white-hot needle with gunmetal tail fins.
- Added `assets/level2/extras/contact_sheet.png` (1400x800), showing all five
  assets at 4x with every strip frame separated.
- Added `assets/level2/extras/NOTES.md` documenting palette, sizes, frame
  counts, key mapping, contact-sheet layout and rebuild instructions.
- Added `tests/assets/test_level2_misc_art.py` with exactly the required test
  names:
  - `test_sizes_and_frames_match_level1`
  - `test_rgba_and_transparent_border`
  - `test_cores_have_six_distinct_frames`
  - `test_build_is_deterministic`

## Test results observed

Command run from the repository root:

```sh
timeout 900 python3 -m unittest tests.assets.test_level2_misc_art -v
```

Result: **PASS**, 4 tests in about 3.6 seconds.

```text
test_build_is_deterministic ... ok
test_cores_have_six_distinct_frames ... ok
test_rgba_and_transparent_border ... ok
test_sizes_and_frames_match_level1 ... ok

Ran 4 tests in 3.609s
OK
```

The determinism test rebuilds all PNG outputs into a temporary directory through
`LEVEL2_MISC_OUT` and compares exact bytes against the rendered deliverables.

## What is left

- Nothing in this ticket's scope.
- Data/key resolution is intentionally untouched and remains owned by the
  separate data ticket.
- I did not run the GUT suite, per the ticket instruction; this is an art-only
  Python unittest ticket and CI runs the broader suite.

## Assumptions and notes

- Level 1 dimensions were treated as authoritative exactly as requested:
  cores 318x53, hit flash 64x64, capsule strip 96x32 (two 48x32 frames), needle
  32x8 (one frame).
- The capsule is adapted to the Level 2 material language rather than copied as
  neon Level 1 art: its pickup readability comes from the squat pill silhouette,
  riveted end caps, hazard chevrons and large glowing power cell.
- Core frame 5 intentionally differs subtly from frame 0 while staying close in
  intensity/position, so all six frames are distinct but the pulse loops cleanly.
- No `data/`, `src/`, `docs/ASSET_CONTRACT.md`, audition art, music, or existing
  test files were modified.
