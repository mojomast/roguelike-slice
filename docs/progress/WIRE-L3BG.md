# WIRE-L3BG: wire level 3 Crimson Vein parallax

## Done
- Replaced the three generic `backgrounds` sub-resources in
  `data/levels/level_3.tres` with four bespoke layers, back to front:
  - `bg_l3a_sky` (placeholder `bg_layer_0`, speed 6.0, `Color(1,1,1,1)`)
  - `bg_l3a_far` (placeholder `bg_layer_1`, speed 14.0, `Color(1,1,1,0.9)`)
  - `bg_l3a_mid` (placeholder `bg_layer_2`, speed 30.0, `Color(1,1,1,0.88)`)
  - `bg_l3a_near` (no explicit placeholder, speed 68.0, `Color(1,1,1,0.82)`)
- Removed the replaced `Resource_bg_far`/`Resource_bg_mid`/`Resource_bg_near`
  sub-resources; resource ids are tidy (`Resource_bg_sky`..`Resource_bg_near`).
- Left `boss_backgrounds` (`bg_l1b_far`, `bg_l1b_mid`, `bg_l1b_near`), `track`,
  `music`, `stage`, `palette`, `vfx_tint`, `protagonist` and all other fields
  unchanged.
- Added `tests/levels/test_level3_backgrounds_wired.gd` with the four named
  tests. No key-map or `data/art` change needed: `blood_flesh` has
  `root_dir = res://assets/level3` and `SkinDef._scan_dir` searches recursively
  (MAX_DEPTH 4), so `bg_l3a_*` resolve from `assets/level3/backgrounds/`.

## Tests run
Each with `timeout 600 tools/run_tests.sh -gselect=<file>.gd`:
- `test_level3_backgrounds_wired.gd` — 4 tests, 4 passing, 55 asserts.
- `test_level_3.gd` — 8 tests, 8 passing.
- `test_background_layer_def.gd` — 2 tests, 2 passing.
- `test_level_2.gd` — 4 tests, 4 passing.
- `test_level2_boss_backdrop.gd` — 2 tests, 2 passing.
- `test_level_art.gd` — 9 tests, 9 passing.
- `test_level_def_integrity.gd` — 4 tests, 4 passing.

Full suite intentionally not run (velocity test rule); GitHub CI is the full gate.

## Assumptions
- `bg_l3a_near` omits `placeholder` as the ticket allows ("no placeholder
  needed"); `BackgroundLayerDef` defaults it to `bg_layer_0`, which is fine
  because the real art resolves and `test_background_layer_def` only requires a
  non-empty placeholder.
- Tints are white with only alpha falloff per NOTES.md, so the art's own
  colour is not crushed.

## Left
- Nothing outstanding for this ticket.

## Failed
- None.
