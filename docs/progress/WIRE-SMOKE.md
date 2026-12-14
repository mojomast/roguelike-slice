# WIRE-SMOKE: wire the smoke_puff strip into the explosions

## Done

- Added one `flipbook` block with `key = "smoke_puff"` to `data/vfx/defs/explode_medium.tres`:
  `duration = 0.7`, `size = 120`, `color = Color(0.82, 0.82, 0.85, 0.75)`,
  `blend = "mix"`, `scale_from = 0.6`, `scale_to = 1.4`. Inserted first in
  `blocks`, so it draws underneath the flash/glow and lingers behind it.
- Same block added to `data/vfx/defs/explode_boss.tres` with
  `duration = 1.1`, `size = 260` and the same colour/blend/scale values.
- Existing blocks and params untouched; both defs only grew by one block.
  Lifetimes already cover the new durations (medium 1.4 s, boss 2.4 s), so
  they were not changed.
- Added `tests/vfx/test_smoke_puff_wired.gd` with the four contract tests:
  - `test_explode_medium_has_smoke_puff_flipbook`
  - `test_explode_boss_has_smoke_puff_flipbook`
  - `test_smoke_puff_resolves_in_every_level_art_set` (levels 1-5)
  - `test_existing_explosion_blocks_kept` (hard-coded 13 medium / 18 boss)

## Test results

All run with `timeout 600 tools/run_tests.sh -gselect=<file>.gd`.

| Test file | Tests | Result |
|---|---|---|
| `tests/vfx/test_smoke_puff_wired.gd` | 4 | 4 passed, 37 asserts |
| `tests/skins/test_level_vfx_coverage.gd` | 4 | 4 passed |
| `tests/vfx/test_vfx_defs.gd` | 6 | 6 passed |
| `tests/vfx/test_vfx_bus.gd` | 8 | 8 passed |
| `tests/vfx/test_vfx_role_colors.gd` | 3 | 3 passed |

The last three are the existing `tests/vfx/` files that load
`explode_medium` / `explode_boss` (found by grep). The smoke test and coverage
test were re-run after the sandbox import pass cleanup and still pass.

## Notes / assumptions

- Level 1 resolves `smoke_puff` from `assets/level1/fx/smoke_puff.png` through
  its `level1_keys.tres` map (6 frames); levels 2-5 resolve their own
  `smoke_puff_strip6.png`. The test checks `texture is Texture2D` and
  `frames == 6` for each level art set.
- The smoke block is placed first in the block array (blocks are added as
  children in order, so first = drawn at the bottom), which keeps the flash
  on top of the lingering smoke.
- Godot's first headless run regenerated many `.import` / `.uid` files for
  pre-existing assets in this sandbox; those untracked generated files were
  removed so only the assigned files remain changed. The new test's `.uid`
  is kept.
- No full-suite run was performed (CI owns that gate).

## Left

- GitHub CI full suite (ubuntu, windows) is the remaining gate.
