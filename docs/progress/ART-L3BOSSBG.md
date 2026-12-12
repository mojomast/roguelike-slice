# ART-L3BOSSBG — Level 3 (Blood) Boss-Fight Parallax Backdrop

## Status: Done

## What is done
- Created procedural Blender 4.5 builder `assets/level3/boss_bg/build.py`:
  - Imports `assets/level1/_shared/neon_style.py` and extends `STYLE` with a darker, higher-contrast wet crimson / bile-amber `boss_palette` matching `assets/level3/track/_build_b/build.py` (tuned darker and more dramatic than the track for boss-fight readability).
  - Deterministic fixed seeds (`SEED_FAR=701`, `SEED_MID=809`, `SEED_NEAR=911`), Eevee Next (`BLENDER_EEVEE_NEXT`), orthographic side-view camera, 2 TAA samples, Fog Glow compositor glare with `192 px` horizontal bleed crop (`2304x1080` render cropped to `1920x1080`) for seamless left-to-right horizontal tiling across `[-20, 0, +20]` world-unit periodic geometry.
  - Supports `LEVEL3_BOSS_BG_OUT` environment variable to redirect outputs.
- Rendered all deliverables directly via `blender -b --factory-startup -noaudio -P assets/level3/boss_bg/build.py` (~12.6 s total):
  - `assets/level3/boss_bg/far.png` (`1920x1080`, 8-bit non-interlaced RGBA): vast pulsing heart-chamber wall with recessed cardiac alcoves, radial septum ribs, and branching arterial trunks (`clear=0.220`, `solid=0.652`, `edge_diff=0.50`, `bullet_lane_mean_value=0.330`, `center=(0.499, 0.544)`).
  - `assets/level3/boss_bg/mid.png` (`1920x1080`, 8-bit non-interlaced RGBA): Gothic bone-and-sinew ribcage arches with bile-amber cartilage nodes, catenary hanging veins with dripping blood beads, and cascading crimson blood falls into a dark clotted basin (`clear=0.588`, `solid=0.354`, `edge_diff=0.36`, `bullet_lane_mean_value=0.442`, `center=(0.499, 0.543)`).
  - `assets/level3/boss_bg/near.png` (`1920x1080`, 8-bit non-interlaced RGBA): wet foreground tendrils, coagulated clot clusters, bile-amber blisters, and slung arterial cables framing top and bottom edges while leaving the central bullet lane completely unobstructed (`clear=0.831`, `solid=0.160`, middle 60% clear `1.000`, `edge_diff=0.83`, `bullet_lane_mean_value=0.000`, `center=(0.499, 0.507)`).
  - `assets/level3/boss_bg/contact_sheet.png` (`1920x1080`, 8-bit non-interlaced RGBA): 2x2 overview showing `far`, `mid`, `near`, and the full stacked 3-layer composite over a dark studio grid.
- Wrote `tests/assets/test_level3_boss_bg.py` with `test_sizes_and_format` (`AC-001`) and `test_keys_resolve` (`AC-002`), validating exact pixel dimensions, 8-bit non-interlaced RGBA format, transparent background, top-row transparency, non-empty centred subjects, seamless horizontal tiling (`edge_diff < 6.0`), bullet-lane readability, and `near.png` central playfield clearance.

## Render notes
- Renderer: Blender 4.5.17 LTS headless (`BLENDER_EEVEE_NEXT`, 2 samples, `exposure=0.02`, Fog Glow glare `threshold=0.56`, `size=6`, `mix=-0.30`).
- Palette & readability: Deepened flesh/bone/crimson tones relative to `assets/level3/track/_build_b` (`far` bullet-lane mean value `0.330` vs `0.580` in `s06_womb_arena/far.png`; `near` bullet-lane occupancy `0` pixels) so bright enemy bullets and the neon cyan protagonist read crisply during boss fights.
- Layer sizing: `1920x1080` (1.5x logical `1280x720`, 16:9) matching `ParallaxBackdrop` (`LevelDef.boss_backgrounds`) and Level 3 track `ART_SCALE = 1.5` loop tiles.
- Data files (`data/levels/level_3.tres`, `data/art/blood_flesh.tres`) were intentionally left untouched; MR.INDIA wires `LevelDef.boss_backgrounds`.

## Test results
- `timeout 1500 python3 -m unittest tests.assets.test_level3_boss_bg -v`: **2/2 passed** (`test_sizes_and_format`, `test_keys_resolve`) in 2.158 s.
- `timeout 900 tools/run_tests.sh`: **542/542 passed** across 145 scripts (13,007 asserts) in 54.147 s.

## What is left
- Nothing for ART-L3BOSSBG. Downstream wiring of `LevelDef.boss_backgrounds` in `data/levels/level_3.tres` is handled by MR.INDIA.

## Assumptions
- `LevelDef.boss_backgrounds` uses `ParallaxBackdrop` horizontally tiling 16:9 layers at `1920x1080` (`1.5x` logical `1280x720`), consistent with `docs/ASSET_CONTRACT.md` and `assets/level1/backgrounds/bg_l1b_*.png`.
- All three boss background layers (`far`, `mid`, `near`) use transparent RGBA backgrounds so they compose cleanly over the arena backdrop/clear colour.
