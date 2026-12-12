# LVL-3 progress: Level 3, the blood level ("Crimson Vein")

## Done

- Rewrote the LVL-3 row and section of `BACKLOG.md` from the old low-poly plan
  to the blood plan (data only, art arrives from the parallel Neon tickets).
- **`data/levels/level_3.tres`** (`LevelDef`, `id = &"level_3"`, `"Crimson Vein"`):
  - `order = 3`, so sector 3 plays it after `level_1` and `level_2`.
  - `stage = stage_3`, `art = blood_flesh`, `protagonist = protagonist_neon`,
    `palette = blood_flesh`, `vfx_tint = blood_flesh`, `track = level_3_track`.
  - Reuses level 2's existing music cue (`stage_hardsurface_pixel`); level 2 has
    no HUD, so `hud` stays null. Keeps three tiled background layers (documented
    `bg_layer_0..2` keys) for the no-track fallback.
- **`data/levels/tracks/level_3_track.tres`** (`LevelTrackDef`, `id = &"level_3_track"`):
  - `art_root = res://assets/level3/track`, built like level 1: four default
    layers (sky LOOP factor 0.1, far 0.25, mid 0.5, near 0.75).
  - Six fixed-id segments, each `2048` px wide, with **no waves and no terrain**
    (visual only): `s01_vein_gate` "Vein Gate", `s02_artery_tunnel`
    "Artery Tunnel", `s03_heart_chamber` "Heart Chamber", `s04_marrow_falls`
    "Marrow Falls", `s05_clot_fields` "Clot Fields", `s06_womb_arena`
    "Womb Arena" (`boss_arena = true`, last segment).
  - Every segment uses a deep red/maroon sky, flesh-pink silhouettes, a hot
    crimson accent, and an `&"arena"` enter event on the womb arena. Missing PNGs
    draw the same procedural placeholders level 1 used before its art landed.
- **`data/art/blood_flesh.tres`** (`SkinDef`, `id = "blood_flesh"`):
  - Rooted at `res://assets/level3`, then the level 2 art folder
    (`res://assets/level2`), then the level 1 set (`neon_synthwave` fallback, which
    itself falls back to the neon audition). Uses `level1_keys` so level 1 file
    names resolve and level 2 files named directly after game keys still win.
  - `fit_to_size = true`; no new art paths are hard-coded in code.
- **`data/levels/palettes/blood_flesh.tres`** (`LevelPalette`, `id = &"blood_flesh"`):
  crimson enemies/danger/boss, flesh-pink secondary, bile-amber bullets and
  capsules, bone text/core, near-black maroon background; the neon hero colours
  stay cyan for contrast.
- **`data/vfx/tints/blood_flesh.tres`** (`VfxTintProfile`, `id = &"blood_flesh"`):
  - Warm red tint `Color(1.15, 0.82, 0.8, 1)`, overbright `1.05`.
  - Glow slightly below neon (`glow_intensity_mult = 0.95`,
    `glow_strength_mult = 0.95` vs neon's `1.1` / `1.0`).
  - `color_roles` includes exactly `&"blood": Color(0.78, 0.03, 0.06)`,
    `&"blood_dark": Color(0.32, 0, 0.03)` and `&"bile": Color(0.9, 0.75, 0.2)`;
    the `&"blood"` key is what switches the gore effects on.
- **`data/stages/stage_3.tres`** (`StageDef`, `id = &"stage_3"`):
  exact copy of `stage_2.tres`'s waves, duration (`48.0`), boss (`dreadnought`),
  mid-boss (`gatekeeper`), scroll speed and layer tint/speed values. Blood
  enemies are hooked in later.
- **`tests/levels/test_level_3.gd`** (and Godot-generated `.uid`) with the six
  named contract tests:
  - `test_level_3_validates`
  - `test_level_3_follows_level_2`
  - `test_level_3_keeps_neon_protagonist`
  - `test_stage_3_waves_name_known_enemies`
  - `test_level_3_tint_enables_blood_role`
  - `test_level_3_track_has_six_blood_segments`

## Test results observed

- `timeout 600 tools/run_tests.sh -gselect=test_level_3.gd`
  - 1 script, **6/6 tests passing**, 272 asserts (0.467 s).
- `timeout 170 godot --headless --path . -s addons/gut/gut_cmdln.gd -gconfig= -gtest=res://tests/player/test_autopilot_v2.gd -gexit`
  - 1 script, **3/3 tests passing**, 12 asserts (49.6 s); seeds 0..7 all win.
- `timeout 170 godot --headless --path . -s addons/gut/gut_cmdln.gd -gconfig= -gtest=res://tests/sim/test_run_sim.gd -gexit`
  - 1 script, **3/3 tests passing**, 7 asserts (12.7 s); seed-7 full run wins
    with the weapon draft.
- `timeout 900 tools/run_tests.sh`
  - **128 scripts, 463/463 tests passing**, 11629 asserts (83.6 s).

## What is left

- Real level 3 art: the Blender/Neon track tickets render
  `assets/level3/track/<segment>/<layer>.png` and the enemies/sprites under
  `assets/level3/`; no data edits are needed for those files to light up.
- Blood-specific enemies and their stage hookups (`stage_3` is intentionally a
  clone of `stage_2` for now).

## Assumptions and notes

- **No existing test blocks this ticket.** No test hard-codes that sector 3
  replays `level_2` or that only two levels exist; `test_level_2_follows_level_1`
  still passes because `level_3` is third and sectors 1/2 remain level 1/2.
- **Autopilot/sims:** `tests/helpers/run_sim.gd` always plays
  `data/stages/stage_1.tres` with `track = null`, so the new level does not
  change the seeded full-run sims. `stage_3` is still an exact copy of `stage_2`
  so the real RunController path keeps the same balance when it reaches sector 3.
- **Track timing:** the six 2048 px segments are laid like level 1, so on the
  real track the boss arrives after the longer scroll rather than at `stage_2`'s
  48 s. Segment waves are intentionally empty (art-only segments); stage waves
  still play through `use_stage_waves`. Balance is unchanged for the tested
  sims, and the empty stretch is expected until blood waves are authored.
- **Import side effects:** the first headless import pass created untracked
  `assets/**/*.import` files; they were removed so only the LVL-3 deliverables
  remain in the working tree (the new `test_level_3.gd.uid` is kept).
