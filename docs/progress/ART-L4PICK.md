# ART-L4PICK Progress Note — Level 4 Blood-Level Pickups

## Status
**Done.** All 7 assigned deliverables are generated, verified, and passing the Python asset acceptance suite; the full Godot GUT suite is green with only the known headless `RenderingDevice` pending test.

## Deliverables
- `assets/level4/build_pickups.py` — procedural Blender 4.5 script with data-driven `STYLE`, `ASSETS`, `BUILDERS`, `OUTLINES`, fixed `SEED = 3307`, no addons, no external textures, and no network. It imports the shared blood palette/geometry/PNG helpers from `assets/level3/build_enemies.py` and player-side cyan/white accents from `assets/level1/_shared/neon_style.py`, both read-only.
- `assets/level4/capsule.png` — `44x22` RGBA 8-bit horizontal blink strip: 2 frames at `22x22` per frame, matching the 2-frame count of `assets/level1/pickups/powerup_capsule.png`. A glowing cyan-white power cell sits in a cool ivory bony casing with rib rings and clasp struts. It has `0` red-dominant pixels, so it does not read as an enemy blood bullet; frame 0 has the cyan core and frame 1 flashes white (`67` differing pixels).
- `assets/level4/pickup_medal.png` — `32x32` RGBA 8-bit, transparent background. Metallic gold medallion with raised rim, top bail ring, crest notches, and a glossy ruby heart inset with a small glint.
- `assets/level4/pickup_bomb.png` — `32x32` RGBA 8-bit, transparent background. Orange-white armored bomb capsule with hot primer and a dark vein trefoil/biohazard-like mark.
- `assets/level4/pickups_contact.png` — `920x420` RGBA 8-bit contact sheet showing all three pickups at `3x` and `1x` over a crop of `assets/level4/track/s01_ink_gate/sky.png`.
- `tests/assets/test_level4_pickups.py` — stdlib unittest contract with `test_sizes_and_format`, `test_keys_resolve`, and the direct AC entry points `sizes_and_format()` / `keys_resolve()`.
- `docs/progress/ART-L4PICK.md` — this note.

## Render notes
- **Engine and camera:** headless Blender 4.5.17 LTS (`blender -b --factory-startup -noaudio -P assets/level4/build_pickups.py`), `BLENDER_EEVEE_NEXT`, 8 render samples, orthographic side camera on `-Y` looking toward `+Y` (`+X` right, `+Z` up), transparent film.
- **Supersampling and outlines:** each sprite frame renders at 4x target size, then downsamples with premultiplied-alpha area averaging in NumPy. The capsule uses a cool teal-slate 1 px outline (`RGBA (8, 20, 28, 255)`) so no red fringe appears; medal and bomb use dark burgundy outlines.
- **Capsule stability:** both blink frames use the same fixed orthographic framing (`center = (0.02, 0.0)`, `ortho_scale = 3.30`), keeping the subject centred at `(0.500, 0.500)` with no jitter.
- **Contact sheet:** uses a left-biased crop of the Level 4 `s01_ink_gate` sky so the central sun and heavy mid-layer silhouettes do not obscure the small pickups; text and panel compositing are NumPy-only inside Blender's Python.
- **Determinism:** fixed seed and fixed camera/crop constants; no network, addons, image textures painted into the sprites, or external assets beyond the repository's Level 4 background crop for the contact sheet.

## Test results observed
1. **Asset contract tests**
   - Command: `timeout 1500 python3 -m unittest tests.assets.test_level4_pickups -v`
   - Result: **2 / 2 tests passed** (`test_sizes_and_format`, `test_keys_resolve`) in `19.277s`, including a fresh headless Blender render into a temporary directory.
   - Direct AC entry points `sizes_and_format()` and `keys_resolve()`: **passed** in a separate `python3` invocation after the unittest run.
2. **Full Godot GUT suite**
   - Command: `timeout 900 tools/run_tests.sh`
   - Result: exit code 0; **220 scripts, 829 / 830 tests passing, 1 risky/pending, 21,241 asserts** in `197.043s`.
   - The single pending test is the pre-existing headless-environment case `tests/gpu_fx/test_neon_storm.gd::test_impulse_semantics_match_cpu` (`RenderingDevice is not available`). Godot also printed its existing shutdown warnings about leaked ObjectDB instances/resources; there were no failures.

## What is left
- Nothing inside the ART-L4PICK scope.

## Assumptions and notes
- The ticket text references `assets/level4/build_enemies.py` as the blood palette source, but that file does not exist on this branch. The existing blood palette/helper module is `assets/level3/build_enemies.py`, so `build_pickups.py` imports that module read-only instead. No shared asset lists or other styles' build scripts were edited.
- `data/art/toon_cel.tres` already has `root_dir = "res://assets/level4"` before its fallback search dirs, so `capsule.png`, `pickup_medal.png`, and `pickup_bomb.png` resolve directly from `assets/level4/` without modifying any `.tres` file.
- `capsule.png` uses logical-size frames (`22x22`) rather than the contract's optional 2x recommendation because the ticket explicitly requires `22x22` per frame and the neighbouring Level 2/3 pickup art uses these exact pixel sizes.
- Godot generated untracked `.import` files during the import/test pass; they were removed afterward. Only the 7 assigned files remain changed.
