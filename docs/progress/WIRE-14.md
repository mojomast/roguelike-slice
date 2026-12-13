# WIRE-14 Progress Note

## What is done

- `data/bosses/plaque_titan.tres`: `sprite_key` changed from the borrowed
  `boss_clot_colossus` to its own `boss_plaque_titan`.
- `data/bosses/aneurysm.tres`: `sprite_key` changed from `boss_clot_colossus`
  to `boss_aneurysm`.
- `data/bosses/leech_queen.tres`: `sprite_key` changed from `boss_hive_mother`
  to `boss_leech_queen`.
- No stats, hitboxes, `core_offset`, phases or patterns changed.
- `data/art/level1_keys.tres`: no edit needed. The `frame_counts` (2) and
  `loop_frames` (1) entries for `boss_plaque_titan`, `boss_aneurysm` and
  `boss_leech_queen` were already added by ART-POSE3, matching how
  `boss_hive_guardian` / `boss_gatekeeper` are declared.
- `docs/ASSET_CONTRACT.md`: no edit needed. Rows for `boss_leech_queen`
  (288x224, 576x224 strip, 2 poses), `boss_plaque_titan` (300x240, 600x240
  strip, 2 poses) and `boss_aneurysm` (280x250, 560x250 strip, 2 poses) were
  already present and match the PNGs under `assets/level3/`.
- Added `tests/boss/test_unwired_boss_hulls.gd` with
  `test_plaque_titan_aneurysm_leech_queen_use_their_own_keys` and
  `test_those_keys_resolve_with_their_declared_pose_count`. It checks the key
  on each def and resolves every key through both `blood_flesh` and
  `neon_synthwave`, asserting one frame per phase, `loop_frames` 1, the
  declared frame size and pose selection.
- Godot generated `tests/boss/test_unwired_boss_hulls.gd.uid`, kept.

## Test results

- `timeout 600 tools/run_tests.sh -gselect=test_unwired_boss_hulls.gd`:
  **2/2 tests, 50 asserts, all passing**.
- `timeout 900 tools/run_tests.sh` (whole GUT suite): **259 scripts,
  1058 tests, 1055 passing, 2 failing, 1 pending (1055/1058), 39,388/39,390
  asserts** in 203 s.
- The 2 failures are stale tests that pin the old stand-in keys. Per the
  ticket they were left untouched:
  - `tests/boss/test_plaque_titan.gd:66` asserts
    `BOSS.sprite_key == "boss_clot_colossus"`; it now receives
    `boss_plaque_titan`.
  - `tests/boss/test_aneurysm.gd:65` asserts
    `BOSS.sprite_key == "boss_clot_colossus"`; it now receives
    `boss_aneurysm`.
- The pending test is the pre-existing
  `tests/gpu_fx/test_neon_storm.gd::test_impulse_semantics_match_cpu`
  (RenderingDevice unavailable headless), unrelated to this ticket.

## What is left

- AC-002 (whole suite green) cannot be met without updating the two stale
  assertions above. They are existing tests outside this ticket's contract, so
  this ticket must not edit them. The owning tickets (BOS-11 for Plaque Titan,
  BOS-12 for Aneurysm) need a follow-up to assert the new own hull keys.

## Assumptions

- `assets/level1/extras/` and `assets/level3/` already ship the three pose
  strips, so both the level 1 and blood art sets resolve the new keys.
- The key-map frame metadata added by ART-POSE3 is the intended declaration;
  adding duplicate entries was unnecessary.
- `twin_lattice` was left alone as instructed (no art yet).
