# LVL-4 progress: Level 4, the toon level ("Cel Shock")

## Done

- **`data/levels/level_4.tres`** (`LevelDef`, `id = &"level_4"`, `"Cel Shock"`):
  - `order = 4`, so sector 4 follows `level_3` in `LevelLibrary`.
  - `stage = stage_4`, `art = toon_cel`, `protagonist = protagonist_neon`,
    `palette = toon_cel`, `vfx_tint = toon_cel`, `track = level_4_track`.
  - Reuses the existing toon music cue `data/music/stage_toon_cel.tres`.
  - Keeps three tiled background layers for the no-track fallback, tinted
    violet/pink to match the toon look.
- **`data/art/toon_cel.tres`** (`SkinDef`, `id = "toon_cel"`):
  - Rooted at `res://assets/level4`, then searches `res://assets/level3`,
    `res://assets/level2` and `res://assets/auditions/toon_cel`, with the
    `neon_synthwave` set as the final fallback (it itself falls back to the
    neon audition). Every enemy/boss/bullet/capsule key resolves before the
    level 4 art lands; missing files draw placeholder art.
  - Uses `level1_keys`, `fit_to_size = true`, 12 fps.
- **`data/levels/palettes/toon_cel.tres`** (`LevelPalette`, `id = &"toon_cel"`):
  bold flat-shaded palette: hot-pink enemies/capsules, sunny-yellow bullets and
  gold, cyan player/shield/laser, violet bosses/secondary, near-black violet
  background, warm off-white text.
- **`data/vfx/tints/toon_cel.tres`** (`VfxTintProfile`, `id = &"toon_cel"`):
  slight magenta/violet tint, `overbright_mult = 1.12`, lower glow than neon
  (`0.9` intensity, `0.95` strength) to keep the flat cel look. Roles are
  `&"ink"` (near-black outline), `&"halftone"` (pink dots) and `&"pop"`
  (sunny yellow). It deliberately carries **no** `&"blood"` role, so gore stays
  off on level 4.
- **`data/stages/stage_4.tres`** (`StageDef`, `id = &"stage_4"`):
  exact copy of `stage_2`'s waves, boss (`dreadnought`), mid-boss
  (`gatekeeper`), scroll speed and layer values, with `duration = 180.0`.
  The long wave phase is intentional so seeded autopilot runs keep winning
  until the later HOOK ticket replaces the waves.
- **`data/levels/tracks/level_4_track.tres`** (`LevelTrackDef`,
  `id = &"level_4_track"`):
  - `art_root = res://assets/level4/track`, four layers
    (sky LOOP factor 0.1, far 0.25, mid 0.5, near 0.75) listed explicitly on
    every segment, with the same four also set as `default_layers`.
  - Eight fixed-id, visual-only segments with no waves and no terrain:
    `s01_ink_gate` "Ink Gate", `s02_cel_boulevard` "Cel Boulevard",
    `s03_comic_city` "Comic City", `s04_candy_chasm` "Candy Chasm",
    `s05_balloon_sky` "Balloon Sky", `s06_paint_factory` "Paint Factory",
    `s07_pop_canyon` "Pop Canyon", `s08_toon_arena` "Toon Arena"
    (`boss_arena = true`, last).
  - Each segment uses a saturated toon sky, violet silhouette, cyan/pink/yellow
    accent and near-black ink colour. Intended art paths are
    `res://assets/level4/track/<segment id>/<sky|far|mid|near>.png`; the track
    resource loads without those PNGs and the renderer draws its procedural
    placeholders, so no redirect to level 3 files was needed.
- **`tests/levels/test_level_4.gd`** (and Godot-generated `.uid`) with exactly
  the four named contract tests:
  - `test_level_4_validates`
  - `test_level_4_keeps_neon_protagonist`
  - `test_level_4_track_has_eight_segments`
  - `test_stage_4_waves_name_known_enemies`
- **`docs/progress/LVL-4.md`** (this note).

## Test results observed

- `timeout 600 tools/run_tests.sh -gselect=test_level_4.gd`
  - 1 script, **4/4 tests passing**, 338 asserts (0.661 s).
- `timeout 900 tools/run_tests.sh`
  - **181 scripts, 706/706 tests passing**, 16225 asserts (290.842 s).
  - Only the pre-existing engine shutdown warnings (`ObjectDB instances leaked`,
    `resources still in use`) were printed; no test failures.

## What is left

- Real level 4 art: the parallel art tickets render
  `assets/level4/track/<segment>/<sky|far|mid|near>.png` (and the
  enemy/boss/sprite sets under `assets/level4/`); no data edits are needed for
  those files to light up.
- The later HOOK ticket replaces `stage_4`'s copied waves with Cel Shock's own.

## Assumptions and notes

- **No existing test blocks this ticket.** Adding a fourth level does not change
  `RunState.TOTAL_SECTORS` (still 3), so the seeded sector map and full-run sims
  still play levels 1-3; `test_level_3_follows_level_2` still passes because
  level 4 sits at index 3.
- **Stage duration / autopilot:** `stage_4` copies `stage_2` exactly and only
  changes duration to 180 s. With the track's last-segment boss arena the
  composed boss warning arrives earlier; the long authored wave phase is dead
  air by design until HOOK replaces it, which keeps the deterministic autopilot
  runs safe rather than harder.
- **Art chain:** the import pass created untracked `assets/**/*.import` files
  and a few unrelated `.uid` files; they were removed so only the LVL-4
  deliverables remain in the working tree (the new `test_level_4.gd.uid` is
  kept).
