# ART-L5E3 Progress Note — Level 5 Biomechanical Enemies (Batch C)

## Status: Done

## Deliverables Created
- `assets/level5/build_enemies_c.py` — procedural headless Blender build script (imports shared PNG I/O, downsampling, outline, camera framing, geometry, and contact-sheet helpers read-only from `assets/level3/build_enemies.py`).
- `assets/level5/enemy_coolant_leech.png` & `assets/level1/extras/enemy_coolant_leech.png` (48x44 RGBA 8-bit, byte-identical).
- `assets/level5/enemy_rivet_mine.png` & `assets/level1/extras/enemy_rivet_mine.png` (48x44 RGBA 8-bit, byte-identical).
- `assets/level5/enemy_gear_grinder.png` & `assets/level1/extras/enemy_gear_grinder.png` (48x44 RGBA 8-bit, byte-identical).
- `assets/level5/enemies_c_contact.png` (920x420 RGBA 8-bit contact sheet showing all three sprites at 1x and 3x over dark and biomech swatches).
- `tests/assets/test_level5_enemies_c.py` — unittest suite with `sizes_and_format` (AC-001) and `keys_resolve` (AC-002).
- `docs/progress/ART-L5E3.md` — this progress note.

## Render Notes
- **Toolchain**: Blender 4.5.17 LTS headless (`blender -b --factory-startup -noaudio -P assets/level5/build_enemies_c.py`), `BLENDER_EEVEE_NEXT`, 8 TAA samples, 2x premultiplied supersample downsample, ortho camera (`margin = 1.14`), transparent film, deterministic `SEED = 5303`.
- **Palette & Style**: Biomechanical world — ribbed ivory bone, deep uncluttered wet sinew, bright chrome pistons/gunmetal, oxidised verdigris/bronze copper, and vivid green-amber glow, framed with a crisp 1px dark outline `(10, 14, 13, 255)` for readability against busy biomech backgrounds while sitting cleanly alongside the neon protagonist.
- **Readability choices**:
  - Fewer, thicker shapes (no thin red/orange line noise) and clean negative space inside each sprite.
  - `enemy_coolant_leech` (48x44): S-curved segmented body (`clear=0.72`, `solid=0.23`, center `0.490, 0.489`), sparse thick bone ribs, chrome dorsal piston spine, three bold glowing green-amber coolant bladders, and twin forward `+X` aimed-pair nozzles.
  - `enemy_rivet_mine` (48x44): Clean oxidised-copper spherical hull (`clear=0.56`, `solid=0.37`, center `0.490, 0.489`), bone armor brow plates, 6 thick radial rivet-spikes with wide negative space between spikes, forward `+X` pressure plunger, rear `-X` copper vent, and a large central green-amber burst core.
  - `enemy_gear_grinder` (48x44): Bold 8-tooth chrome-and-bone cogwheel (`clear=0.48`, `solid=0.44`, center `0.490, 0.489`), recessed dark cavity ring for interior negative space, three thick sinew spokes, glowing green-amber furnace axle, forward `+X` copper ram-hood/chrome fang, and rear `-X` steam exhaust.

## Test Results
- `timeout 1500 python3 -m unittest tests.assets.test_level5_enemies_c -v`
  - **Passed**: 2/2 tests (`test_keys_resolve`, `test_sizes_and_format`) in 18.055s (renders fresh PNGs in a temp dir via Blender, checks sizes, RGBA 8-bit, transparent corners/background, non-empty subject, bounding-box centering, byte-identity between `assets/level5/` and `assets/level1/extras/`, and key resolution).
- `timeout 900 tools/run_tests.sh`
  - **Passed**: 194 scripts, 745/745 tests passed, 16799 asserts in 125.148s (exit 0).

## What Is Left
- Nothing remaining for `ART-L5E3`.

## Assumptions
- All three sprites use exact pixel dimensions `48x44` ("about 48x44").
- Sprites are rendered in side view facing `+X` (right), matching `assets/level1/extras/enemy_sniper.png` and existing Level 3 enemy sprites so `SkinnedSprite` `flip_h` faces them left in-game.
- Untracked Godot `.import` and `.uid` files generated during headless `tools/run_tests.sh` import outside this ticket's lease were cleaned up so only the 10 assigned files appear in the working tree diff.
