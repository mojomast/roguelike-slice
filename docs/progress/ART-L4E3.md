# Progress Note: ART-L4E3 (Level 4 Toon Enemy Sprites — Batch C)

## Summary
Implemented the procedural Blender toon/cel enemy sprite pipeline for Level 4 batch C (`assets/level4/build_enemies_c.py`), rendered all three 48x44 RGBA enemy sprites to both `assets/level4/` and `assets/level1/extras/`, generated the 1x/3x contact sheet (`assets/level4/enemies_c_contact.png`), and added the acceptance test suite (`tests/assets/test_level4_enemies_c.py`).

## Deliverables
- `assets/level4/build_enemies_c.py` — procedural Blender 4.5 build script (imports shared PNG/bounds/downsampling/contact-sheet helpers from `assets/level3/build_enemies.py` without editing any existing script).
- `assets/level4/enemy_jelly_blob.png` & `assets/level1/extras/enemy_jelly_blob.png` — `48x44` RGBA 8-bit.
- `assets/level4/enemy_crayon_sprinter.png` & `assets/level1/extras/enemy_crayon_sprinter.png` — `48x44` RGBA 8-bit.
- `assets/level4/enemy_stamp_press.png` & `assets/level1/extras/enemy_stamp_press.png` — `48x44` RGBA 8-bit.
- `assets/level4/enemies_c_contact.png` — `840x380` RGBA 8-bit contact sheet showing all three enemies at 1x (on both dark neon and busy toon halftone swatches) and 3x.
- `tests/assets/test_level4_enemies_c.py` — acceptance tests covering `sizes_and_format` (AC-001) and `keys_resolve` (AC-002).
- `docs/progress/ART-L4E3.md` — this progress note.

## Render Notes
- **Engine & Pipeline**: Headless Blender 4.5.17 LTS (`blender -b --factory-startup -noaudio -P assets/level4/build_enemies_c.py`), `BLENDER_EEVEE_NEXT`, 4 samples, `Standard` view transform, `None` look, transparent film, orthographic side-view camera (`+X` facing right so in-game `SkinnedSprite.flip_h` faces enemies left), 4x supersampling (`192x176`) downsampled via premultiplied area averaging to `48x44`.
- **Determinism**: Fixed `SEED = 4303`; all geometry, palette hex values, toon ramp stops, halftone parameters, lighting, and camera margins are declared as top-level constants in `STYLE` and geometry tables.
- **Toon Style & Readability**:
  - **Palette**: Saturated fills — hot pink (`#FF2E93`), sunny yellow (`#FFD829`), cyan (`#18E0FF`), violet (`#8A3FFC`), crisp white highlights (`#FFFFFF`), and heavy near-black ink (`#100C1C`).
  - **Cel Shading & Halftone Dots**: 3-tone `CONSTANT` `ShaderToRGB -> ValToRGB` ramp (shadow / midtone / highlight) combined with a procedural XZ-plane Voronoi halftone dot grid masked into the shadow band.
  - **Heavy Black Ink Outlines**: 3D inverted-hull `SOLIDIFY` ink outlines on internal parts plus an 8-connected 1px outer black ink silhouette outline post-downsample so sprites pop cleanly against both busy cartoon backgrounds and dark neon backgrounds alongside the NEON protagonist.
- **Sprite Designs**:
  - `enemy_jelly_blob` (`48x44`, clear=44%, solid=52%, center=(0.490, 0.489)): Bouncy hot-pink wobbly dome, scalloped violet skirt, sunny-yellow crown bubble, trailing drips at `-X`, expressive cartoon eyes, and a glowing cyan shooter spout at `+X`.
  - `enemy_crayon_sprinter` (`48x44`, clear=70%, solid=25%, center=(0.500, 0.489)): Chunky cyan wax crayon with conical point at `+X`, sunny-yellow paper wrapper with ink & hot-pink stripes, determined cartoon eye + angled brow, violet wax tail cap, and yellow/hot-pink speed fins at `-X`.
  - `enemy_stamp_press` (`48x44`, clear=55%, solid=41%, center=(0.490, 0.489)): Ergonomic violet stamp handle at `-X`, sunny-yellow collar ring, cyan stamp body block with cartoon eyes, thick hot-pink rubber die pad at `+X`, and five alternating yellow/cyan ink-nozzle nubs telegraphing its 5-bullet fan.

## Verification & Test Results
1. **Asset Acceptance Tests (`timeout 1500 python3 -m unittest tests.assets.test_level4_enemies_c -v`)**:
   - **Result**: PASS (`Ran 2 tests in 13.566s — OK`)
   - `test_sizes_and_format` (AC-001 `sizes_and_format`): rendered all three sprites and contact sheet via headless Blender into a temp directory; verified exact `48x44` pixel size, RGBA 8-bit format, transparent background & corners, non-empty centered subjects, byte-identical `level4` and `extras` copies, and valid `840x380` contact sheet.
   - `test_keys_resolve` (AC-002 `keys_resolve`): verified all committed PNGs exist in `assets/level4/`, resolve via `data/art/neon_synthwave.tres` to `assets/level1/extras/`, match byte-for-byte, and pass the sprite contract.
   - Also verified module-level `sizes_and_format()` and `keys_resolve()` entry points directly (`ALIASES_OK`).
2. **Full Godot GUT Suite (`timeout 900 tools/run_tests.sh`)**:
   - **Result**: PASS (`EXIT:0`)
   - Scripts: `194`
   - Tests: `745`
   - Passing Tests: `745`
   - Asserts: `16799`
   - Time: `163.266s`

## What Is Left
- None. All deliverables are complete, uncommitted, and verified; stray Godot `.import` and unrelated `.uid` files created during the headless import pass were removed so only the 10 assigned files appear in `git status`.

## Assumptions
- Because no Level 4 `SkinDef` `.tres` exists in `data/art/` yet, `test_keys_resolve` validates direct resolution under `assets/level4/` as well as `SkinDef` search-dir resolution under `data/art/neon_synthwave.tres` (`assets/level1/extras/`).
- All enemy sprites are authored facing `+X` (right) in Blender orthographic side view to match `assets/level1/extras/enemy_sniper.png` and existing Level 3 enemies (`SkinnedSprite.flip_h` flips them to face left in-game).
