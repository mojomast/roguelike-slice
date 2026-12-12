# ART-BOS9 Progress: Clot Colossus (Level 3 Blood Mid-Boss)

## Done

- Authored procedural Blender 4.5 build script `assets/level3/build_boss_b29.py` (fixed `SEED = 2901`, no addons, no network, no external textures; imports shared neon palette and image helpers from `assets/level1/_shared/neon_style.py` and `assets/level1/extras/build.py` without modifying them).
- Rendered all ART-BOS9 deliverables:
  - `assets/level3/boss_clot_colossus.png` — `256x224` RGBA 8-bit, transparent background, facing `+X` (like `enemy_sniper` and `boss_hive_mother`).
  - `assets/level1/extras/boss_clot_colossus.png` — `256x224` RGBA 8-bit neon-rimmed copy sharing the exact same silhouette (`IoU = 0.9971` at `alpha >= 64`) so `boss_clot_colossus` resolves in `neon_synthwave` as well as `blood_flesh`.
  - `assets/level3/boss_b29_contact.png` — `1280x640` RGBA 8-bit side-by-side contact sheet displaying both sprites at `2x` (`512x448`) over blood-maroon (left) and neon-void (right) panels.
- Added stdlib-only acceptance test `tests/assets/test_level3_boss_b29.py` implementing `AC-001` (`sizes_and_format`) and `AC-002` (`keys_resolve`) as both `unittest.TestCase` methods and module-level entry points.

## Render Notes

- **Engine & Camera**: Headless `BLENDER_EEVEE_NEXT` (`blender -b --factory-startup -noaudio -P assets/level3/build_boss_b29.py`), orthographic side camera (`distance = 18.0`, `frame_width = 5.05`, `margin = 1.04`, facing `+X`), `film_transparent = True`, 8 samples (blood) / 4 samples (neon with `FOG_GLOW` glare). Total render time: `27.05s`.
- **Silhouette & Anatomy**:
  - Hulking asymmetric coagulated body built from 5 displaced icosphere lobes (`wet_core` wet crimson underneath) layered with 9 cracked scab-crust armor plates (`crust` near-black coagulated maroon, high roughness + procedural noise bump) and glowing arterial fissure veins threading between the plates.
  - Two swollen glowing clot sacs protruding from the upper (`+Z`) and lower (`-Z`) flanks, anchored by dark coagulated muscular collars and clasped by fibrin straps, each filled with bright bile-amber/hot-amber pustule nodes so both flank sacs read unmistakably as separate targetable weak points.
  - Forward-facing (`+X`) coagulation maw with twin coagulated mandible horns, bone-amber tooth spurs, brow spurs, and bile-amber glints nestled in crust seams; 4 trailing fibrin tendrils on `-X` balance the silhouette horizontally.
- **Palette & Lighting**:
  - Blood version matches `data/levels/palettes/blood_flesh.tres` (`blood_dark`, `wet_crimson`, `arterial_bright`, `bile_amber` glints) lit by key, crimson fill, warm amber rim sun lights, and a close specular wet-glint point light, under `AgX - Medium High Contrast`.
  - Dark outline pass (2 px circular numpy dilation in deep coagulated maroon `(0.028, 0.003, 0.006)`) frames the blood silhouette cleanly.
  - Neon-rimmed copy reuses the exact same 3D geometry and camera with `neon_style.STYLE` materials (`void`/`hull`, glowing `magenta` fissures, `orange`/`white` flank sacs, `cyan` accents) plus a 2 px cyan-to-magenta neon rim outline pass.
- **Measured Sprite Metrics**:
  - `assets/level3/boss_clot_colossus.png`: `256x224`, RGBA 8-bit, `clear = 0.583`, `solid = 0.407`, corners `(0, 0, 0, 0)`, subject bbox `(17, 20)-(234, 203)`, center `(0.490, 0.498)`.
  - `assets/level1/extras/boss_clot_colossus.png`: `256x224`, RGBA 8-bit, `clear = 0.583`, `solid = 0.406`, corners `(0, 0, 0, 0)`, subject bbox `(17, 20)-(234, 203)`, center `(0.490, 0.498)`.
  - Silhouette IoU (`alpha >= 64`): `0.9971` (`23674 / 23743`).
  - `assets/level3/boss_b29_contact.png`: `1280x640`, RGBA 8-bit, `solid = 1.000`.

## Test Results

- `timeout 1500 python3 -m unittest tests.assets.test_level3_boss_b29 -v`
  - **2/2 tests passing** (`test_sizes_and_format`, `test_keys_resolve`) in `0.358s`; module-level `sizes_and_format()` and `keys_resolve()` entry points also verified.
- `timeout 900 tools/run_tests.sh`
  - **129 scripts, 469/469 tests passing**, `11672` asserts in `59.249s`.

## What Is Left

- None for ART-BOS9. Wiring `boss_clot_colossus` into Level 3 stage/boss `.tres` data belongs to separate gameplay/stage tickets.

## Assumptions & Notes

- `assets/level3/build_enemies.py` and Level 3 enemy PNGs are not present on this base commit (authored on parallel branches), so `assets/level3/build_boss_b29.py` is self-contained for blood geometry/materials while aligning its palette with `data/levels/palettes/blood_flesh.tres` and `data/vfx/tints/blood_flesh.tres` and importing `neon_style` and `extras_build` for the neon-rimmed copy and image compositing.
- Untracked `*.import` files created by Godot's headless import pass during `tools/run_tests.sh` were removed so only the six assigned deliverables remain in the working tree.
