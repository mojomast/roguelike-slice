# WIRE-16 Progress Note

## What is done

- `data/levels/level_2.tres`: added three `BackgroundLayerDef` sub-resources
  (`Resource_boss_far` / `Resource_boss_mid` / `Resource_boss_near`) and a
  `boss_backgrounds` array, mirroring level 3's layout:
  - `bg_l2b_far`, placeholder `bg_layer_0`, speed `6.0`
  - `bg_l2b_mid`, placeholder `bg_layer_1`, speed `22.0`
  - `bg_l2b_near`, placeholder `bg_layer_2`, speed `54.0`, `front = false`
  - Tints are near-neutral white (`0.96/0.94/0.92` RGB, alpha `1`) so the
    existing art shows through.
  - Stage, music, art, palette, tint and the three normal `backgrounds` are
    untouched.
- `data/art/level1_keys.tres`: added the three aliases next to the existing
  `bg_l1b_*` rows: `bg_l2b_far` -> `far`, `bg_l2b_mid` -> `mid`,
  `bg_l2b_near` -> `near`.
- `docs/ASSET_CONTRACT.md`: three rows after `bg_l1b_near` documenting the new
  keys, speeds and the measured PNG size (all three are `1920x1080`).
- `tests/levels/test_level2_boss_backdrop.gd` (plus Godot-generated `.uid`):
  - `test_level2_declares_three_boss_layers` loads `level_2.tres` directly and
    checks the three boss layers exist in far/mid/near order with their keys,
    placeholders, increasing speeds, behind-ship `front = false` and neutral
    tints.
  - `test_level2_boss_layer_keys_resolve` looks each key up through a `SkinDef`
    built on the shared `data/art/level1_keys.tres` map and
    `res://assets/level2`, asserting a real texture (1 frame) at
    `assets/level2/boss_bg/{far,mid,near}.png`, not the placeholder.

## Test results seen

- `timeout 600 tools/run_tests.sh -gselect=test_level2_boss_backdrop.gd`:
  **2/2 tests passing, 44 asserts**.
- `timeout 900 tools/run_tests.sh` (whole suite, run once):
  **388 scripts, 1659 tests, 1656 passing, 3 pending/risky, 0 failing,
  85,699 asserts**. The 3 pending tests are the pre-existing
  `tests/gpu_fx/test_neon_storm.gd` cases that need a RenderingDevice
  (unavailable headless).

## What is left

- Nothing in this ticket's lease.

## Assumptions / notes

- No existing test pins level 2 as having no boss backdrop, so nothing was
  blocked or skipped.
- `data/art/hardsurface_pixel.tres` (not in this ticket's lease) still points
  level 2 at `data/art/audition_keys.tres`, not `level1_keys.tres`. The
  `bg_l2b_*` aliases were declared in `level1_keys.tres` exactly as the ticket
  asked, and the resolution test exercises that shared map against the level 2
  art folder. If runtime `level.art` lookups should resolve the new keys
  directly, `audition_keys.tres` needs matching aliases in a follow-up ticket
  that owns that file.
- A whole-project import pass left generated `*.import` sidecars for existing
  art; per the retry note these were not cleaned up. Only the listed
  deliverables are intended changes.
