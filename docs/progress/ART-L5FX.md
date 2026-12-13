# ART-L5FX Progress Note — Level 5 Hive Forge Set-Piece Sprites

## What Is Done

Created the procedural Blender 4.5 set-piece build pipeline, rendered all five Level 5 Hive Forge set-piece sprites and the contact sheet, and added the acceptance test suite:

- `assets/level5/setpieces/build.py` — Procedural Blender 4.5 script (`BLENDER_EEVEE_NEXT`, 6 TAA samples, orthographic side-view camera facing `+X`, transparent RGBA 8-bit PNG output, deterministic fixed seed `507`, `FOG_GLOW` glare, numpy dark outline pass and contact sheet compositor). Imports `assets/level1/_shared/neon_style.py` as its base `STYLE` and extends it with the Level 5 Hive Forge biomech palette (ribbed bone, wet sinew, gleaming/dark chrome, oil sheen, copper, oxidised patina, glossy black cable, steam whites, and green-amber emissive glow).
- `assets/level5/setpieces/steam_plume.png` (`192x480`) — Tall billowing column of white steam venting from a heavy dark-chrome and copper floor grate with amber under-glow.
- `assets/level5/setpieces/piston_column.png` (`256x192`) — Heavy horizontal chrome piston and hydraulic cylinder assembly with copper/patina bands, iridescent dark oil-sheen sleeves and drips, sinew hose, and glowing green-amber gauge.
- `assets/level5/setpieces/hive_cell_cluster.png` (`240x160`) — Cluster of 7 bold glowing amber/green-amber hexagonal hive cells fused with ribbed bone arches, spurs, and wet sinew tendrils.
- `assets/level5/setpieces/cable_loop.png` (`128x128`) — Looped bundle of glossy black power cables bound by chrome/patina clamps with heavy copper ferrules, exposed copper terminal pins, and subtle green-amber sparks.
- `assets/level5/setpieces/rib_arch.png` (`320x240`) — Bone-and-chrome ribcage arch anchored on copper/dark-chrome plinths with 7 thick curved bone ribs, dorsal spurs, wet sinew cables, glossy black conduit, and green-amber root nodes.
- `assets/level5/setpieces/contact_sheet.png` (`1600x900`) — All five set-piece sprites framed over a dark Hive Forge backdrop with copper/green scale grid.
- `tests/assets/test_level5_setpieces.py` — Stdlib-only unittest suite implementing `sizes_and_format` (AC-001) and `keys_resolve` (AC-002).

## Render Notes

- Engine: Blender 4.5.17 LTS headless (`blender -b --factory-startup -noaudio -P assets/level5/setpieces/build.py`), `BLENDER_EEVEE_NEXT`, 6 samples, `Standard` view transform, `Medium High Contrast` look, exposure `-0.10`.
- Silhouette & readability: Used fewer, thicker geometric/organic primitives with clear negative space and a 2px dark outline (`#040605` linear `(0.014, 0.022, 0.020)`, strength `0.98`, preserving 2px transparent corners) so sprites separate cleanly over the dark Level 5 track layers and sit alongside the neon protagonist.
- Measured sprite metrics:
  - `steam_plume.png`: `192x480` RGBA 8-bit, clear `0.388`, solid `0.612`, corners `(0,0,0,0)`, bbox center `(0.497, 0.495)`
  - `piston_column.png`: `256x192` RGBA 8-bit, clear `0.576`, solid `0.424`, corners `(0,0,0,0)`, bbox center `(0.484, 0.479)`
  - `hive_cell_cluster.png`: `240x160` RGBA 8-bit, clear `0.415`, solid `0.585`, corners `(0,0,0,0)`, bbox center `(0.500, 0.491)`
  - `cable_loop.png`: `128x128` RGBA 8-bit, clear `0.565`, solid `0.435`, corners `(0,0,0,0)`, bbox center `(0.496, 0.508)`
  - `rib_arch.png`: `320x240` RGBA 8-bit, clear `0.668`, solid `0.332`, corners `(0,0,0,0)`, bbox center `(0.498, 0.498)`
  - `contact_sheet.png`: `1600x900` RGBA 8-bit

## Test Results

1. `timeout 1500 python3 -m unittest tests.assets.test_level5_setpieces -v`
   - Ran 2 tests in 43.514s (`test_keys_resolve`, `test_sizes_and_format`) — **OK** (2/2 passed, 0 failures, 0 errors; re-rendered cleanly into a temporary `LEVEL5_OUT` directory and verified committed PNGs resolve via `data/art/biomech.tres`).
   - Verified AC-001 (`sizes_and_format`) and AC-002 (`keys_resolve`) entry points directly — **OK**.
2. `timeout 900 tools/run_tests.sh`
   - Scripts: `228`, Tests: `872`, Passing Tests: `871`, Risky/Pending: `1` (`tests/gpu_fx/test_neon_storm.gd::test_impulse_semantics_match_cpu` — headless `RenderingDevice` unavailable), Failures: `0`, Asserts: `29117`, Time: `315.671s` — **GREEN**.

## What Is Left

Nothing — all deliverables are generated, tested, and verified.

## Assumptions

- `data/art/biomech.tres` already searches `res://assets/level5` recursively (skipping dot/underscore directories), so placing the five PNGs in `assets/level5/setpieces/` resolves their keys without modifying `data/art/biomech.tres` or `data/art/level1_keys.tres`.
- Generated `.import` and unrelated `.uid` files produced by Godot's `--import` pass were cleaned up so only the nine assigned files appear in the diff.
