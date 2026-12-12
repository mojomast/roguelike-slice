# ART-L5BOSSBG — Level 5 (Hive Forge) Boss-Fight Parallax Backdrop

## What is done
- Created procedural Blender 4.5 build script `assets/level5/boss_bg/build.py`:
  - Imports `assets/level1/_shared/neon_style.py` (`STYLE`) and extends it with a darker, higher-contrast Hive Forge biomechanical boss palette (`boss_palette`) matching `assets/level5/track/_build_a..c` (ribbed bone, wet sinew, dark chrome pistons, oxidised copper/patina, restrained green-amber glow, and soft steam).
  - Uses Eevee Next (`samples = 2`), orthographic side-view camera (`-Y` looking `+Y`, `Z` up), transparent film, deterministic seeds (`SEED_FAR=503`, `SEED_MID=607`, `SEED_NEAR=719`), and periodic tiling across `(-WORLD_W, 0, +WORLD_W)` with `GLARE_BLEED_PX = 192` cropped to `1920x1080` for seamless horizontal wrapping.
  - Emphasises fewer, thicker structural silhouettes and generous negative space so the neon protagonist ship and enemy bullets remain legible.
- Rendered all four PNG deliverables (1920x1080, 8-bit non-interlaced RGBA, straight alpha):
  - `assets/level5/boss_bg/far.png`: vast forge-hive wall with arched furnaces, vertical exhaust flues, bold honeycomb hex-cell clusters, and horizontal bone/copper conduits.
  - `assets/level5/boss_bg/mid.png`: three biomechanical chrome piston towers with oxidised copper collars, ribbed bone buttresses and arches, wet sinew tension cables, and translucent venting steam plumes.
  - `assets/level5/boss_bg/near.png`: foreground cables, wet sinew hoses, and riveted armor brackets framing top and bottom margins while leaving the central playfield clear.
  - `assets/level5/boss_bg/contact_sheet.png`: 2x2 overview of `far`, `mid`, `near`, and stacked composite over dark forge-void backing.
- Added contract unittest suite `tests/assets/test_level5_boss_bg.py` implementing `test_sizes_and_format` and `test_keys_resolve`.

## Render notes & measured metrics
- Total headless Blender render time: **32.7s** (`blender -b --factory-startup -noaudio -P assets/level5/boss_bg/build.py`).
- Measured PNG properties:

| File | Size | Format | Clear | Solid | Subject Center (x, y) | Edge Diff | Bullet-Lane Mean V | Mid-60% Clear |
|---|---:|---|---:|---:|---|---:|---:|---:|
| `far.png` | 1920x1080 | 8-bit RGBA | 0.333 | 0.656 | (0.499, 0.533) | 0.437 | 0.220 | 0.387 |
| `mid.png` | 1920x1080 | 8-bit RGBA | 0.584 | 0.310 | (0.499, 0.541) | 0.356 | 0.377 | 0.552 |
| `near.png` | 1920x1080 | 8-bit RGBA | 0.847 | 0.141 | (0.499, 0.502) | 0.671 | 0.000 | 1.000 |
| `contact_sheet.png` | 1920x1080 | 8-bit RGBA | — | — | — | — | — | — |

## Test results
- `timeout 1500 python3 -m unittest tests.assets.test_level5_boss_bg -v`: **2/2 passed** (`test_sizes_and_format`, `test_keys_resolve`) in 3.727s.
- `timeout 900 tools/run_tests.sh`: **212 scripts, 804/804 tests passed, 18728 asserts** in 149.042s (exit 0).

## What is left
- None for ART-L5BOSSBG. Wiring `LevelDef.boss_backgrounds` in `data/` is intentionally left to MR.INDIA per ticket scope.

## Assumptions
- Followed `assets/level3/boss_bg/` and `docs/ASSET_CONTRACT.md` for seamless 1920x1080 (1.5x logical 1280x720) looping boss backdrop layers (`far.png`, `mid.png`, `near.png`, `contact_sheet.png`).
- Removed untracked `.import` and unrelated `.uid` files generated during Godot's headless import pass so only the seven assigned deliverables remain in the working tree.
