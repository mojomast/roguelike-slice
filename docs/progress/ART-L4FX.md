# ART-L4FX Progress Note — Level 4 (Cel Shock) Set-Piece Sprites

## Summary of Work Completed

Implemented the procedural Blender 4.5 build pipeline (`assets/level4/setpieces/build.py`) and rendered all 5 Cel Shock set-piece sprites plus `contact_sheet.png`, along with contract acceptance tests (`tests/assets/test_level4_setpieces.py`).

### Deliverables Created
- `assets/level4/setpieces/build.py` — Procedural headless Blender 4.5 script importing `assets/level1/_shared/neon_style.py` and `assets/auditions/toon_cel/build.py` (no shared files modified).
- `assets/level4/setpieces/ink_fall.png` — `192x480` RGBA 8-bit: pouring column of glossy black ink from a violet/cyan inkwell spout with bold cyan/white/pink sheen streaks and a wide curled splash + bouncing ink droplets at the bottom.
- `assets/level4/setpieces/stage_curtain.png` — `256x192` RGBA 8-bit: draped hot-pink and violet cartoon theatre curtain with scalloped valance, sunny-yellow rod finials, braided tie-backs, and chunky cyan-banded tassels.
- `assets/level4/setpieces/paint_drip_cluster.png` — `240x160` RGBA 8-bit: chunky violet/cyan floating ledge covered in dripping hot-pink, electric-cyan, sunny-yellow, and violet paint blobs with glossy white highlights and falling teardrops.
- `assets/level4/setpieces/balloon_bunch.png` — `128x128` RGBA 8-bit: cluster of 5 glossy cartoon balloons (hot pink, sunny yellow, cyan, violet) with curved white specular beans, thick wavy ink strings, and a tied yellow/cyan ribbon bow.
- `assets/level4/setpieces/candy_arch.png` — `320x240` RGBA 8-bit: bold striped candy-cane archway (alternating hot pink, cream, cyan, sunny yellow bands) anchored on violet/yellow gumdrop pedestals with a peppermint-medallion keystone at the apex.
- `assets/level4/setpieces/contact_sheet.png` — `1600x900` RGBA 8-bit overview displaying all 5 set pieces framed on a dark violet Cel Shock studio grid backdrop.
- `tests/assets/test_level4_setpieces.py` — Stdlib-only unittest validating `sizes_and_format` (AC-001) and `keys_resolve` (AC-002).

## Render Notes

- **Engine & Camera**: Blender 4.5.17 LTS headless (`blender -b --factory-startup -noaudio -P assets/level4/setpieces/build.py`), `BLENDER_EEVEE_NEXT`, 8 TAA render samples, orthographic camera (`sensor_fit = "HORIZONTAL"`) looking along `+Y` (side view facing `+X`), `film_transparent = True`, Standard view transform (`look = "None"`).
- **Cel Shock Look**: Uses flat-shaded `ShaderNodeShaderToRGB` + `CONSTANT` color ramp cel materials from `toon_cel` extended with saturated Cel Shock fills (`hot_pink #ff3d9a`, `sunny_yellow #ffd84f`, `cyan #2ce0ff`, `violet #9554ff`, `ink_gloss #2b254a`). Combines inverted-hull `SOLIDIFY` mesh outlines (`mesh_thickness = 0.065`) for crisp internal separation with a uniform 2D numpy alpha-dilated black ink outer border (`#141022`, `3px` for large set pieces, `2px` for `128x128` `balloon_bunch`) and clean alpha thresholding so silhouettes pop over Level 4 backgrounds and sit cleanly with the neon protagonist.
- **Determinism**: Fixed seed (`STYLE["seed"] = 407`), no external textures, no addons, no network access, pure procedural geometry + numpy compositing. Supports `LEVEL4_OUT` env var for isolated test renders.

### Asset Measurements

| Sprite | Size | Format | Clear Alpha | Solid Alpha | BBox Center (cx, cy) | Edge Max Alpha (T, B, L, R) |
| --- | --- | --- | --- | --- | --- | --- |
| `ink_fall.png` | 192x480 | RGBA 8-bit | 0.523 | 0.455 | (0.503, 0.502) | (0, 0, 0, 0) |
| `stage_curtain.png` | 256x192 | RGBA 8-bit | 0.476 | 0.502 | (0.498, 0.479) | (0, 0, 0, 0) |
| `paint_drip_cluster.png` | 240x160 | RGBA 8-bit | 0.493 | 0.468 | (0.498, 0.491) | (0, 0, 0, 0) |
| `balloon_bunch.png` | 128x128 | RGBA 8-bit | 0.586 | 0.379 | (0.508, 0.500) | (0, 0, 0, 0) |
| `candy_arch.png` | 320x240 | RGBA 8-bit | 0.640 | 0.344 | (0.498, 0.502) | (0, 0, 0, 0) |
| `contact_sheet.png` | 1600x900 | RGBA 8-bit | 0.000 | 1.000 | (0.500, 0.499) | — |

## Test Results

1. **Asset Acceptance Tests**:
   - Command: `timeout 1500 python3 -m unittest tests.assets.test_level4_setpieces -v`
   - Result: **2/2 passed** (`test_keys_resolve`, `test_sizes_and_format`) in `45.340s` (includes full headless Blender re-render into a fresh temporary directory via `LEVEL4_OUT`).
2. **Full Godot GUT Suite**:
   - Command: `timeout 900 tools/run_tests.sh`
   - Result: **871/872 passing, 0 failures, 1 pending** (`tests/gpu_fx/test_neon_storm.gd::test_impulse_semantics_match_cpu` skipped in headless mode because `RenderingDevice` is unavailable), 228 scripts, 29,117 asserts, `228.326s`.

## Assumptions & Remaining Work

- None. All acceptance criteria (`AC-001`, `AC-002`) pass, full GUT suite is green, and only the 9 assigned files are modified/added (untracked Godot `.import` and unrelated `.uid` files generated during headless import were cleaned up).
