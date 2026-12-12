# LVL-6: Level 2: hard-surface pixel

## Done

- Added `data/art/hardsurface_pixel.tres` (`SkinDef`, `id = "hardsurface_pixel"`):
  - Points at `res://assets/auditions/hardsurface_pixel` using `res://data/art/audition_keys.tres` (since `assets/level2/` does not exist yet).
  - Uses `fit_to_size = false` and `pixel_scale = 0.5` (2x authored pixel art drawn without aspect fitting), `anim_fps = 12.0`.
- Added `data/levels/palettes/hardsurface_pixel.tres` (`LevelPalette`, `id = &"hardsurface_pixel"`):
  - Deep space blue background (`#080d1a`), red enemy hardware, cool steel secondary accents, and hot amber/orange enemy fire and boss core; hero colours keep the neon defaults.
- Added `data/vfx/tints/hardsurface_pixel.tres` (`VfxTintProfile`, `id = &"hardsurface_pixel"`):
  - Warms effects toward orange (`tint = Color(1.12, 0.86, 0.66, 1)`), with `overbright_mult = 1.05` and `glow_bloom_add = 0.01`.
- Added `data/stages/stage_2.tres` (`StageDef`, `id = &"stage_2"`, `"Iron Lattice"`):
  - 16 waves over `duration = 48.0` s (`scroll_speed = 95.0`), using only existing enemy defs from `data/enemies/` (`dart`, `weaver`, `turret`, `spinner`, `carrier`, `hatch`, `walker`) across `LINE`, `COLUMN`, `V`, `STAGGER`, `SNAKE`, and `PINCER` formations, ending with `res://data/bosses/core_warden.tres`.
- Added `data/levels/level_2.tres` (`LevelDef`, `id = &"level_2"`, `"Iron Lattice"`):
  - `order = 2` so sector 2 plays it directly after `level_1`.
  - `protagonist = res://data/art/protagonist_neon.tres` (keeps the neon protagonist).
  - `backgrounds` defines three tiled parallax layers (`bg_layer_0`, `bg_layer_1`, `bg_layer_2`) with `track = null` (keeps `ParallaxBackdrop`).
  - `music` references the existing `res://data/music/stage_hardsurface_pixel.tres` cue without modifying `data/music/`.
- Added `tests/levels/test_level_2.gd` (and Godot-generated `tests/levels/test_level_2.gd.uid`) with the four named contract tests:
  - `test_level_2_validates`
  - `test_level_2_follows_level_1`
  - `test_level_2_keeps_neon_protagonist`
  - `test_stage_2_waves_name_known_enemies`

## Test results

- `timeout 600 tools/run_tests.sh -gselect=test_level_2.gd`
  - 1 script, 4 tests, 4 passing, 97 asserts (0.56s).
- `timeout 900 tools/run_tests.sh`
  - 80 scripts, 319 tests, 319 passing, 3955 asserts (52.078s).
  - Whole-run simulations (`tests/sim/test_run_sim.gd`, `tests/player/test_autopilot_v2.gd` seeds 0..7), asset contract (`tests/skins/test_asset_contract.gd`), sector map (`tests/core/test_sector_map.gd`), and level library (`tests/levels/test_level_library.gd`) all stayed green with `level_2` active in sector 2.

## What is left

- Nothing for LVL-6. All deliverables and acceptance criteria are complete.

## Assumptions and notes

- **Nearest-neighbour filtering:** Hard-surface pixel art (`assets/auditions/hardsurface_pixel`, upscaled 4x pixel blocks) is intended to render with `CanvasItem.TEXTURE_FILTER_NEAREST`. Neither `SkinDef`, `SkinnedSprite`, nor `ParallaxBackdrop` currently exposes a per-art-set texture filter mode (and `ParallaxBackdrop` sets `TEXTURE_FILTER_LINEAR` on its sprites), and those files are outside LVL-6's lease. A small follow-up ticket can add a `texture_filter` export to `SkinDef` and apply it in `SkinnedSprite` and `ParallaxBackdrop` so `hardsurface_pixel.tres` can opt into nearest filtering in data.
- **Future `assets/level2/` drop-in:** When art workers land dedicated files under `assets/level2/`, prepend `"res://assets/level2"` to `search_dirs` (or set `fallback`) in `data/art/hardsurface_pixel.tres`.
- **Import side effects:** Godot's initial import pass created untracked `assets/level1/**/*.import` files; those were removed so the working tree contains only the LVL-6 deliverables (including `tests/levels/test_level_2.gd.uid`).
