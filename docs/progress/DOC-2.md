# DOC-2 progress: Levels reference

## Done

- Wrote `docs/LEVELS.md` (229 lines) as a concise, factual reference:
  - how a `LevelDef`/`LevelLibrary` level works (fields, `order`, `activate()`,
    sector order, track vs tiled backgrounds, art-set fallback, palette, tint,
    HUD, music);
  - a reference table for levels 1-5 with id, order, name, art style, stage,
    track, mid-boss and end boss;
  - one section per level with the stage file, wave count, duration, scroll
    speed, wired enemy ids, mid-boss and end-boss ids, track file and segment
    names;
  - plain statements of what is **not wired**: level 4's toon bosses
    (`windup_giant`, `ink_tyrant`) and toon enemies, and level 5's biomech
    bosses (`hive_guardian`, `forge_core`) and biomech enemies, exist as data
    and tests only and are not referenced by `stage_4` / `stage_5`;
  - a "how to add a level" checklist drawn from levels 3, 4 and 5 (LevelDef,
    art keys and fallback chain, palette, tint colour roles, track, stage,
    enemies/bosses and the hook ticket, ASSET_CONTRACT rows, named tests).
- No code, data, asset or test edits. No test file added (DOC-2 is docs only).

## Files read

- `AGENTS.md`, `ARCHITECTURE.md`, `BACKLOG.md` (LVL-1..LVL-5 sections),
  `docs/ASSET_CONTRACT.md` (skimmed), `docs/art/LEVEL_TRACK_SPEC.md` (headers).
- `src/levels/level_library.gd`, `src/levels/level_def.gd`,
  `src/stage/stage_def.gd`, `src/stage/track/segment_def.gd`,
  `src/stage/track/level_track_def.gd`, `src/core/run_state.gd`.
- `data/levels/level_1.tres` .. `level_5.tres`,
  `data/levels/tracks/level_1_track.tres`, `level_3_track.tres`,
  `level_4_track.tres`, `level_5_track.tres`,
  `data/levels/palettes/*.tres`, `data/vfx/tints/*.tres`,
  `data/stages/stage_1.tres` .. `stage_5.tres`, `data/art/neon_synthwave.tres`,
  `hardsurface_pixel.tres`, `blood_flesh.tres`, `toon_cel.tres`,
  `biomech.tres`, `data/music/*.tres`, every `data/enemies/*.tres` and
  `data/bosses/*.tres` id/display name (grep), plus `data/enemies` /
  `data/bosses` sprite keys for the unwired level 4/5 sets.
- `tests/levels/test_level_2.gd`, `test_level_3.gd`, `test_level_4.gd`,
  `test_level_5.gd`, `test_level_library.gd`; progress notes `LVL-3.md`,
  `LVL-4.md`, `LVL-5.md`, `BOS-L4M.md`, `BOS-L4E.md`, `BOS-L5M.md`,
  `BOS-L5E.md`.

## Test results observed

- `timeout 900 tools/run_tests.sh`
  - **212 scripts, 804/804 tests passing, 18728 asserts, 144.005 s.**
  - Only the pre-existing engine shutdown warnings (`63 ObjectDB instances
    were leaked at exit`, `8 resources still in use at exit`) were printed; no
    test failed.

## What is left

- Nothing for DOC-2. Later tickets can update `docs/LEVELS.md` when the
  HOOK-L4 / HOOK-L5 tickets wire the toon and biomech enemies and bosses into
  `stage_4` / `stage_5`.

## Assumptions and notes

- Level 1 has no `order` field in `level_1.tres`; the document says the
  `LevelDef` default of 1 applies, which matches `test_level_2`'s ordering.
- `stage_3.tres` still carries `duration = 48.0` while its extra blood waves run
  to 97 s; the document notes that `LevelTrackDef.compose_stage()` recomputes
  the played duration from the track so the boss arrives at the arena.
- No existing test blocks this ticket; only the two assigned docs files were
  added and left uncommitted.
