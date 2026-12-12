# LVL-6B: Per-art-set texture filtering

## Done

- Added exported `texture_filter: CanvasItem.TextureFilter = CanvasItem.TEXTURE_FILTER_LINEAR` to `SkinDef` (`src/skins/skin_def.gd`) and included `"texture_filter"` in the dictionary returned by `SkinDef.lookup()`. Existing skins without an explicit override stay `TEXTURE_FILTER_LINEAR`.
- Updated `SkinnedSprite.refresh()` (`src/skins/skinned_sprite.gd`) to apply the looked-up entry's `texture_filter` (falling back to `CanvasItem.TEXTURE_FILTER_LINEAR` for placeholder art or missing keys), updating live on `EventBus.skin_changed` and variant changes.
- Updated `ParallaxBackdrop` (`src/stage/parallax_backdrop.gd`) to stop forcing `TEXTURE_FILTER_LINEAR` on its layer sprites and instead apply the active art set's `texture_filter` (resolving via `SkinLibrary.active_art()` / `LevelLibrary.current().art` and falling back to `CanvasItem.TEXTURE_FILTER_LINEAR`), including per-layer entry filter values when art resolves.
- Set `texture_filter = 1` (`CanvasItem.TEXTURE_FILTER_NEAREST`) in `data/art/hardsurface_pixel.tres` so Level 2's hard-surface pixel art renders crisp while Level 1 (`neon_synthwave.tres`) and the neon protagonist (`protagonist_neon.tres`) remain `TEXTURE_FILTER_LINEAR`.
- Added `tests/skins/test_texture_filter.gd` (and Godot-generated `tests/skins/test_texture_filter.gd.uid`) with the four named contract tests:
  - `test_skin_def_defaults_to_linear`
  - `test_skinned_sprite_uses_skin_filter`
  - `test_parallax_backdrop_uses_level_art_filter`
  - `test_level_2_art_is_nearest`

## Test results

- `timeout 600 tools/run_tests.sh -gselect=test_texture_filter.gd`
  - 1 script, 4 tests, 4 passing, 23 asserts (0.491s).
- `timeout 900 tools/run_tests.sh`
  - 84 scripts, 330 tests, 330 passing, 4054 asserts (56.431s).
  - `tests/skins/*`, `tests/stage/test_parallax_backdrop.gd`, and `tests/levels/*` all stayed green.

## What is left

- Nothing for LVL-6B. All deliverables and acceptance criteria are complete.

## Assumptions and notes

- `SkinDef.lookup()` propagates `texture_filter` from whichever `SkinDef` resolved the key (including `protagonist` or `fallback`), so Level 2 keeps the neon protagonist rendered with `TEXTURE_FILTER_LINEAR` while Level 2 enemies and backdrops use `TEXTURE_FILTER_NEAREST`.
- Godot's initial import pass generated untracked `assets/level1/**/*.import` files; those were removed so the working tree contains only the LVL-6B assigned files (including `tests/skins/test_texture_filter.gd.uid`).
