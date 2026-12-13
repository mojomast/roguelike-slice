# WIRE-15B Progress Note

## What is done
- Wired the five Level 3 boss core sprite keys to their own six-frame strips:
  - `data/bosses/heart_of_the_vein.tres` -> `boss_heart_of_the_vein_core`
  - `data/bosses/clot_colossus.tres` -> `boss_clot_colossus_core`
  - `data/bosses/plaque_titan.tres` -> `boss_plaque_titan_core`
  - `data/bosses/aneurysm.tres` -> `boss_aneurysm_core`
  - `data/bosses/leech_queen.tres` -> `boss_leech_queen_core`
  - Only `core_sprite_key` changed in each file; stats, hitboxes,
    `core_offset`, `core_radius` and `sprite_key` are untouched.
- Added `frame_counts` entries of `6` for the five keys in
  `data/art/level1_keys.tres`, next to their hull entries, matching the existing
  `boss_ink_tyrant_core` declaration style. Nothing else in that file changed.
- Added five core strip rows to `docs/ASSET_CONTRACT.md` beside the Level 4/5
  core rows.
- Added `tests/bosses/test_core_sprites_l3.gd` (plus its Godot-generated
  `.gd.uid`) following `test_core_sprites_l45.gd`, with exactly:
  - `test_level3_bosses_use_their_own_core_keys`
  - `test_level3_core_keys_resolve_with_six_frames`
  The tests resolve every key through `data/art/blood_flesh.tres` (which falls
  back to `neon_synthwave`) and assert 6 frames of 53x53, a 318x53 texture, the
  boss's own PNG, and that it is not the shared `boss_core_warden_core` strip.

## Test results
- Named tests:
  `timeout 600 tools/run_tests.sh -gselect=test_core_sprites_l3.gd`
  - PASS: 1 script, 2 tests, 2 passing, 56 asserts (0.398s).
- Whole suite: `timeout 900 tools/run_tests.sh`
  - 402 scripts, 1706 tests, 1698 passing, 5 failing, 3 risky/pending
    (`test_neon_storm.gd`, RenderingDevice unavailable headless),
    86754/86760 asserts, 675.167s.
  - The 5 failures are pre-existing tests that still pin the old stand-in key
    or the old level-dir assumption. Per the ticket I did **not** edit them.
    They need a follow-up ticket to update their expectations:
    - `tests/boss/test_heart_of_the_vein.gd:70` -- asserts
      `boss_core_warden_core`.
    - `tests/boss/test_aneurysm.gd:66` -- asserts `boss_core_warden_core`.
    - `tests/boss/test_leech_queen.gd:67` -- asserts `boss_core_warden_core`.
    - `tests/boss/test_plaque_titan.gd:67` -- asserts `boss_core_warden_core`.
    - `tests/skins/test_level3_art_coverage.gd:96` -- asserts every boss key
      resolves under `res://assets/level3`; its allow-list at line 15 still
      contains only `boss_core_warden_core`, while the new core PNGs live in
      `assets/level1/extras/`.

## What is left
- AC-003 (whole suite green) is blocked by the five existing tests listed above.
  Fixing them requires editing test files outside this ticket's lease, which the
  ticket explicitly forbids ("If an existing test pins the old stand-in key, do
  NOT edit it"). A follow-up ticket should update those expectations.

## Assumptions
- The five core PNGs already exist on main at
  `assets/level1/extras/<key>.png` (318x53, six 53x53 frames), as the ticket says.
- Level 3 resolves the new keys through `blood_flesh` -> `neon_synthwave`
  search dirs (`assets/level1`, `assets/level1/extras`); no art files were
  added or touched.
- Generated `.import` files and unrelated `.uid` files from the import pass were
  removed so only the ticket's files remain in the working tree.
