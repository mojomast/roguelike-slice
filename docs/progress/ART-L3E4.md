# ART-L3E4 Progress Note — Level 3 Blood-Level Enemies (Batch 33)

## Status
**Done.** All assigned deliverables are generated, verified, and passing both the Python asset contract suite and the full Godot GUT suite.

## Deliverables
- `assets/level3/build_enemies_b33.py` — procedural Blender 4.5 script importing helpers from `assets/level3/build_enemies.py` (without modifying existing scripts), with data-driven `STYLE`, `ASSETS`, `BUILDERS`, and fixed `SEED = 3304` (no addons, no external textures, no network).
- `assets/level3/enemy_antibody.png` and `assets/level1/extras/enemy_antibody.png` — identical `56x56` RGBA 8-bit PNGs, transparent background, Y-shaped pale-violet antibody hunter with wet crimson collar/hinge, bile-amber hunter eye, glowing violet-white/amber binding tips, and `1px` dark outline.
- `assets/level3/enemy_tapeworm_head.png` and `assets/level1/extras/enemy_tapeworm_head.png` — identical `72x48` RGBA 8-bit PNGs, transparent background, ridged alternating cream-and-crimson worm head with dark intersegmental creases, bile-amber sensory pores, lateral scolex suckers, forward hooked sucker mouth with 10 curved ivory hooks, and `1px` dark outline.
- `assets/level3/enemies_b33_contact.png` — `720x400` RGBA 8-bit contact sheet showing both sprites at `3x` over a blood-red panel and `1x` over a split dark/blood-red swatch.
- `tests/assets/test_level3_enemies_b33.py` — acceptance test suite (`sizes_and_format` / `AC-001` and `keys_resolve` / `AC-002`).
- `docs/progress/ART-L3E4.md` — this progress note.

## Render Notes
- **Engine & Camera:** Headless Blender 4.5.17 LTS (`blender -b --factory-startup -noaudio -P assets/level3/build_enemies_b33.py`), `BLENDER_EEVEE_NEXT`, `taa_render_samples = 8`, orthographic side camera at `-Y` looking toward `+Y` with `+X` right and `+Z` up.
- **Facing Convention:** Both sprites are rendered facing `+X` (right) in the PNG, matching `assets/level3/build_enemies.py`, `src/skins/skinned_sprite.gd` ("All art faces right; set flip_h for things that fly left"), and `src/enemies/enemy_def.gd` (`flip: bool = true`) so in-game enemies face left toward the player.
- **Supersampling & Outline:** Reuses `l3_base.downsample_premultiplied` (`2x` supersampling: `112x112` and `144x96` downsampled to `56x56` and `72x48`) and `l3_base.apply_dark_outline` (`1px` dark burgundy-black outline `RGBA (16, 3, 7, 255)`) for readability over Level 3 red backgrounds.
- **Materials & Lighting:** Extends `l3_base.STYLE` in memory with wet clearcoat pale-violet (`antibody_body`, `antibody_core`), emissive glowing binding tips (`binding_tip`, `binding_hot`), and warm cream proglottid materials (`cream_ridge`, `cream_flesh`), combined with the existing `wet_crimson`, `glossy_crimson`, `deep_flesh`, `vein`, `bile_glow`, `bile_hot`, `tooth`, and `gullet` materials and the 3-sun + wet-glint lighting rig.
- **Determinism & Mirroring:** Fixed `SEED = 3304`; pure stdlib + Blender's bundled NumPy for PNG I/O and contact-sheet compositing. Each sprite is written to `assets/level3/` and mirrored byte-for-byte to `assets/level1/extras/`.
- **Measured Metrics:**
  - `enemy_antibody.png`: `56x56` RGBA 8-bit, `clear=0.726`, `solid=0.215`, bbox `(3, 6)-(52, 49)`, center `(0.491, 0.491)`.
  - `enemy_tapeworm_head.png`: `72x48` RGBA 8-bit, `clear=0.622`, `solid=0.332`, bbox `(4, 10)-(67, 37)`, center `(0.493, 0.490)`.
  - `enemies_b33_contact.png`: `720x400` RGBA 8-bit, `solid=1.000`.
- **Godot `.import` files:** Removed all untracked `*.import` files created during `tools/run_tests.sh` so only the 8 assigned files are present in the working tree.

## Test Results
1. **Asset contract tests:**
   - Command: `timeout 1500 python3 -m unittest tests.assets.test_level3_enemies_b33 -v`
   - Result: **2 / 2 passed** (`test_sizes_and_format`, `test_keys_resolve`) in `5.260s` (including full headless Blender re-render into a temporary directory).
   - Direct AC entry points (`sizes_and_format()`, `keys_resolve()`): **passed**.
2. **Full Godot GUT suite:**
   - Command: `timeout 900 tools/run_tests.sh`
   - Result: **137 scripts, 514 / 514 tests passed, 12472 asserts** in `51.44s`.

## What Is Left / Assumptions
- Nothing left within the ART-L3E4 scope.
- `data/art/` is outside this ticket's file lease; `test_keys_resolve` verifies that both keys resolve under `res://assets/level3` and via `data/art/neon_synthwave.tres` (`res://assets/level1/extras`) using `SkinDef`'s directory scan rules.
