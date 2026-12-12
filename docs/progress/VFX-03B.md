# VFX-03B progress: wire colour-role remaps into VFX spawn path

## Done

- Wired `VfxTintProfile.resolve_color_for(VfxBus.tint, role, base)` into `src/vfx/vfx_instance.gd` (`VfxInstance.play`):
  - Added static `VfxInstance.color_role_for(p_def, opts)` resolving a colour role from `opts["color_role"]` (String or StringName), `VfxDef` resource metadata `metadata/color_role`, or `color_role:<name>` tags, without modifying `vfx_def.gd`.
  - Added static `VfxInstance.resolve_opts(p_def, opts)` that resolves the active `VfxBus.tint` colour for the role against `opts.get("color", Color.WHITE)` and forwards the resolved `"color"` in `_opts` to every block (both synchronous and delayed) on each `play()`. Untagged defs and neutral/level-1 tints leave `opts` unchanged with no extra allocation.
  - Because resolution happens on `VfxInstance.play()`, pooled instances reused across level tint changes pick up the active tint immediately.
- Tagged the explosion `VfxDef` resources with `metadata/color_role = &"explosion"`:
  - `data/vfx/defs/explode_small.tres`
  - `data/vfx/defs/explode_medium.tres`
  - `data/vfx/defs/explode_boss.tres`
- Added the level 2 explosion colour-role remap to `data/vfx/tints/hardsurface_pixel.tres`:
  - `color_roles = { &"explosion": Color(1.6, 1.2, 0.85, 1) }` (hot orange-white).
- Added `tests/vfx/test_vfx_role_colors.gd` (and Godot-generated `tests/vfx/test_vfx_role_colors.gd.uid`) with the three named contract tests:
  - `test_pool_applies_role_color_from_tint`
  - `test_untagged_defs_keep_base_color`
  - `test_level_2_tint_remaps_explosions`

## Test results

- `timeout 600 tools/run_tests.sh -gselect=test_vfx_role_colors.gd`
  - 1 script, 3/3 tests passed, 89 asserts (0.563s).
- `timeout 900 tools/run_tests.sh`
  - 84 scripts, 329 tests, 329 passing, 4114 asserts (52.323s), all tests passed.

## Left / assumptions

- None for VFX-03B; `src/vfx/vfx_pool.gd` required no changes because `VfxBus.play()` and `VfxBus.attach()` forward `opts` directly to `VfxInstance.play()`.
- Untracked `.png.import` files recreated under `assets/level1/` during Godot's `--import` pass were removed so only the assigned files appear in the working tree.
