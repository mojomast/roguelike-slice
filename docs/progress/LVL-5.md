# LVL-5 progress: Level 5, the biomech level ("Hive Forge")

## Done

- **`data/levels/level_5.tres`** (`LevelDef`, `id = &"level_5"`, `"Hive Forge"`):
  - `order = 5`, so sector 5 plays it after the earlier levels.
  - `stage = stage_5`, `art = biomech`, `protagonist = protagonist_neon`,
    `palette = biomech`, `vfx_tint = biomech`, `track = level_5_track`.
  - Uses the existing biomech music cue `data/music/stage_biomech.tres`
    ("Marrow Engine"), whose OGG is already in `assets/music/`.
  - Keeps three tiled `bg_layer_0..2` backgrounds for the no-track fallback,
    tinted dark green/bone rather than red.
- **`data/art/biomech.tres`** (`SkinDef`, `id = "biomech"`):
  - Rooted at `res://assets/level5`, then the earlier level art folders
    (`level4`, `level3`, `level2`), ending in the `neon_synthwave` set (which
    itself covers `level1` and the neon audition). Every core sprite key still
    resolves while the real pixel art is pending.
  - Uses `level1_keys` so generic game keys keep their aliases.
- **`data/levels/palettes/biomech.tres`** (`LevelPalette`, `id = &"biomech"`):
  - Bone-green enemies, oxidised-copper bosses/accents, green-amber bullets and
    capsules, dark moss background. The neon hero colours stay cyan for contrast.
- **`data/vfx/tints/biomech.tres`** (`VfxTintProfile`, `id = &"biomech"`):
  - Green-amber tint `Color(0.82, 1.08, 0.68, 1)` (G > R > B), slightly hotter
    glow than the neutral profile.
  - `color_roles` contains `bile`, `explosion` and `steam`; it deliberately has
    **no** `blood` or `blood_dark` role.
- **`data/stages/stage_5.tres`** (`StageDef`, `id = &"stage_5"`):
  - Starts as an exact copy of `stage_2.tres`'s waves, bosses (Dreadnought,
    Gatekeeper) and layer settings, with `duration = 180.0` so seeded autopilot
    runs still clear it. A later HOOK ticket replaces the waves.
- **`data/levels/tracks/level_5_track.tres`** (`LevelTrackDef`):
  - `art_root = res://assets/level5/track`, four default layers (sky LOOP 0.1,
    far 0.25, mid 0.5, near 0.75).
  - Eight fixed-id visual-only segments (`2048` px wide, no terrain, no waves):
    - `s01_bone_gate` "Bone Gate"
    - `s02_sinew_corridor` "Sinew Corridor"
    - `s03_piston_heart` "Piston Heart"
    - `s04_coolant_veins` "Coolant Veins"
    - `s05_hive_forge` "Hive Forge"
    - `s06_neural_spire` "Neural Spire"
    - `s07_chrome_gullet` "Chrome Gullet"
    - `s08_core_arena` "Core Arena" (`boss_arena = true`, last segment)
  - Each segment uses a dark green/bone/copper placeholder palette with a
    green-amber accent, so missing PNGs draw the same procedural placeholders
    level 3 used before its track art landed.
- **`tests/levels/test_level_5.gd`** (plus Godot-generated `.uid`) with the
  four named contract tests:
  - `test_level_5_validates`
  - `test_level_5_keeps_neon_protagonist`
  - `test_level_5_track_has_eight_segments`
  - `test_stage_5_waves_name_known_enemies`

## Intended track art paths

The track resource stores no texture references: paths are computed as
`art_root/<segment id>/<layer>.png`. Missing files are tolerated by the same
procedural placeholder path level 3 used, so no layer needed to be pointed at a
level 3 file. The art tickets should land:

- `assets/level5/track/s01_bone_gate/{sky,far,mid,near}.png`
- `assets/level5/track/s02_sinew_corridor/{sky,far,mid,near}.png`
- `assets/level5/track/s03_piston_heart/{sky,far,mid,near}.png`
- `assets/level5/track/s04_coolant_veins/{sky,far,mid,near}.png`
- `assets/level5/track/s05_hive_forge/{sky,far,mid,near}.png`
- `assets/level5/track/s06_neural_spire/{sky,far,mid,near}.png`
- `assets/level5/track/s07_chrome_gullet/{sky,far,mid,near}.png`
- `assets/level5/track/s08_core_arena/{sky,far,mid,near}.png`

## Test results observed

- `timeout 600 tools/run_tests.sh -gselect=test_level_5.gd`
  - 1 script, **4/4 tests passing**, 275 asserts (0.765 s).
- `timeout 900 tools/run_tests.sh`
  - **181 scripts, 706/706 tests passing**, 16162 asserts (280.54 s).

## What is left

- Real level 5 sprites in `assets/level5/` and track art in
  `assets/level5/track/`; no data edits are needed for those files to light up.
- The later biomech HOOK ticket replaces `stage_5`'s copied `stage_2` waves.

## Assumptions and notes

- **No existing test is blocked.** Level ordering tests only pin levels 1-3;
  `level_5` is last, so `for_sector(99)` now resolves to it as intended.
- **Autopilot safety:** `stage_5` keeps `stage_2`'s exact waves and bosses and
  lengthens the pre-boss duration to 180 s, so seeded runs keep winning. The
  tracked level composes its boss timing from the track length.
- **Track tolerance:** `LevelTrackDef` only validates segment data and computes
  PNG paths; it does not load textures. `art_spec()`/the streamer fall back to
  procedural placeholders when the files are absent, matching level 3.
- **Import side effects:** the headless import pass created untracked
  `assets/**/*.import` files and `.uid` files for unrelated existing scripts;
  they were removed so only the LVL-5 deliverables (and the new test `.uid`)
  remain in the working tree.
