# ART-BOS-L5M: Level 5 Mid-Boss — Hive Guardian

## Status
Done. All deliverables generated, verified, and tested.

## Deliverables
- `assets/level5/build_boss_l5m.py` — procedural Blender 4.5 build script (imports shared helpers from `assets/level1/_shared/neon_style.py`, `assets/level1/extras/build.py`, and `assets/level3/build_boss_b29.py` without editing them).
- `assets/level5/boss_hive_guardian.png` — 280x250 RGBA 8-bit sprite, transparent background, facing right (`+X`).
- `assets/level1/extras/boss_hive_guardian.png` — byte-identical copy so `boss_hive_guardian` resolves in `neon_synthwave`.
- `assets/level5/boss_l5m_contact.png` — 1152x620 RGBA 8-bit contact sheet showing `boss_hive_guardian` at 1x (280x250) and 2x (560x500).
- `tests/assets/test_level5_boss_l5m.py` — stdlib-only unittest suite with `sizes_and_format` (AC-001) and `keys_resolve` (AC-002).
- `docs/progress/ART-BOS-L5M.md` — this progress and render note.

## Render Notes
- **Engine & Camera**: Headless Blender 4.5.17 LTS (`blender -b --factory-startup -noaudio -P assets/level5/build_boss_l5m.py`), Eevee (`BLENDER_EEVEE_NEXT`), 8 TAA samples, AgX / Medium High Contrast (`exposure = 0.18`), orthographic pure side view (`-Y` looking `+Y`, `Z` up, `frame_width = 4.72`, `margin = 1.06`), transparent film, deterministic fixed seed (`SEED = 5101`), no addons or external textures.
- **Silhouette & Biomechanical Design**:
  - Central dark wet-sinew thoracic core framed by ivory bone carapace plates and four thick, widely spaced arched ribs exposing a glowing green-amber hive core inside.
  - Forward-facing (`+X`) bone skull helm with oxidised-copper visor collar, glowing green-amber optic eye, mandible horns, and chrome cheek pistons.
  - Symmetric upper (`+Z`) and lower (`-Z`) articulated chrome piston-limbs reaching forward (`+X`) with oxidised-copper shoulder sockets and elbow drums, glowing green-amber elbow pressure nodes, bone forearm armor sheaths, and bone/chrome pincer claws — leaving clear negative space between the limbs and central torso.
  - Four aft-angled oxidised-copper steam vents with iron rims and green-amber base slits, rear copper reactor drum, bone tail spur, and thick wet-sinew hoses.
  - Crisp 2-px dark biomechanical silhouette outline composited in numpy.
- **Measured Sprite Metrics (`boss_hive_guardian.png`)**:
  - Dimensions: `280x250`, RGBA 8-bit (color type 6, non-interlaced).
  - Alpha coverage: `58.5%` transparent background, `40.2%` solid subject, all 4 corners transparent (`alpha = 0`).
  - Subject bounding box: `(6, 25)` to `(262, 224)`, normalized center `(0.479, 0.498)` (margins: L 6 px, R 17 px, T 25 px, B 25 px).
  - Render time: `30.68s` total for sprite + identical copy + contact sheet.

## Test Results
- **Asset Unit Tests** (`timeout 1500 python3 -m unittest tests.assets.test_level5_boss_l5m -v`):
  - `test_sizes_and_format` (`sizes_and_format` / AC-001): PASS
  - `test_keys_resolve` (`keys_resolve` / AC-002): PASS
  - Total: **2/2 passed** (0.65s).
- **Full GUT Test Suite** (`timeout 900 tools/run_tests.sh`):
  - Scripts: **194**
  - Tests: **745 / 745 passed**
  - Asserts: **16,799**
  - Time: `141.66s`

## What Is Left
- Nothing for ART-BOS-L5M. All assigned deliverables are complete and uncommitted.

## Assumptions
- `data/art/` does not yet contain a Level 5 biomech `.tres` art set (that belongs to a separate level ticket), so `test_keys_resolve` verifies resolution through `data/art/neon_synthwave.tres` (`res://assets/level1/extras/boss_hive_guardian.png`) and directly in `res://assets/level5` (`assets/level5/boss_hive_guardian.png`).
- Generated Godot `*.import` files from running `tools/run_tests.sh` were removed so only the six assigned deliverables appear in the working tree diff.
