# WIRE-11 progress note: level 4/5 boss core sprites

## Done

- Pointed the four level 4/5 bosses at their own core art keys (only the
  `core_sprite_key` line changed in each file; stats, hitboxes, `core_offset`
  and `core_radius` are untouched):
  - `data/bosses/windup_giant.tres` -> `boss_windup_giant_core`
  - `data/bosses/ink_tyrant.tres` -> `boss_ink_tyrant_core`
  - `data/bosses/hive_guardian.tres` -> `boss_hive_guardian_core`
  - `data/bosses/forge_core.tres` -> `boss_forge_core_core`
- Added four `frame_counts` entries of `6` to `data/art/level1_keys.tres`
  (`boss_windup_giant_core`, `boss_ink_tyrant_core`,
  `boss_hive_guardian_core`, `boss_forge_core_core`). The PNGs are named
  `<key>.png` with no `_strip<N>` suffix, so this table is what turns each
  318x53 file into six 53x53 frames. Nothing else was added or changed.
- Added four contract rows in `docs/ASSET_CONTRACT.md`, directly after the
  level 4/5 boss hull rows: 318x53 strip, six 53x53 frames, keyed to the
  Windup Giant / Ink Tyrant (level 4 toon) and Hive Guardian / Forge Core
  (level 5 biomech).
- Wrote `tests/bosses/test_core_sprites_l45.gd` with exactly the two named
  tests. The resolution test checks each key through `toon_cel` (level 4) or
  `biomech` (level 5): six frames, 53x53 frame size, a 318x53 texture, a path
  containing the key's own PNG name, and a path different from the shared
  `boss_core_warden_core` stand-in. The `.uid` Godot generated for the new
  script is kept.

## Test results seen

- Targeted: `timeout 600 tools/run_tests.sh -gselect=test_core_sprites_l45.gd`
  - 1 script, 2/2 tests passing, 46 asserts.
  - `test_level45_bosses_use_their_own_core_keys` PASS
  - `test_level45_core_keys_resolve_with_six_frames` PASS
- Whole suite: `timeout 900 tools/run_tests.sh`
  - 243 scripts, 960 tests: 955 passing, 4 failing, 1 pending
    (`test_impulse_semantics_match_cpu`, RenderingDevice unavailable headless),
    36,197/36,201 asserts.
  - The 4 failures are the pre-existing out-of-lease boss tests that still
    pin the retired shared core key:
    - `tests/boss/test_windup_giant.gd:69`
    - `tests/boss/test_ink_tyrant.gd:73`
    - `tests/boss/test_hive_guardian.gd:68`
    - `tests/boss/test_forge_core.gd:70`
    Each fails only with `["boss_<name>_core"] expected to equal
    ["boss_core_warden_core"]`.

## What is left / blocker

- The whole suite cannot go green inside this ticket's lease. The four files
  above assert the exact old `core_sprite_key` literal, which this ticket is
  required to change. They are existing tests and are not in this ticket's
  assigned files, so per the hard rule ("never edit, skip or weaken existing
  tests; if one blocks you, stop and say why") they were left untouched.
- A follow-up ticket that owns `tests/boss/test_{windup_giant,ink_tyrant,
  hive_guardian,forge_core}.gd` should update just that assertion in each file
  to the boss's own core key. Weakening or skipping is not needed; the
  assertions stay exact, only the expected value changes. Once that lands the
  suite returns to green with the same 4 asserts adjusted.

## Assumptions

- `toon_cel` is the level 4 art set and `biomech` is the level 5 art set, as
  declared in `data/art/*.tres`; the test loads those resources directly
  rather than depending on the active level.
- The six frames loop as one pulse pose (no `loop_frames` override), matching
  `shockwave_ring` / `smoke_puff`; the ticket asked for frame counts only.
- Generated `.import` caches and foreign `.uid` files from the headless import
  pass were removed after the final run; only the new test script's `.uid` is
  retained.
