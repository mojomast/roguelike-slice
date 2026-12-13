# DOC-3 progress: refresh the levels reference

## Done

- Re-read the level, stage, track, boss, enemy, art-set, palette and tint data
  and rewrote `docs/LEVELS.md` (279 lines) so every statement matches main:
  - **Levels 4 and 5 now have real stages.** `stage_4` has 54 waves (1.5-145 s),
    `duration = 180.0`, mid-boss `windup_giant` at 80.0 s and end boss
    `ink_tyrant`; `stage_5` has 64 waves (0.8-139.6 s), keeps every stage 2
    wave/time pair, adds 34 biomech waves, and uses `hive_guardian` at 82.0 s
    and `forge_core`. The old "copied stage 2 / placeholder bosses" text is
    gone.
  - **Real boss keys.** Updated the level 4/5 entries to show the shipped hull
    keys `boss_windup_giant`, `boss_ink_tyrant`, `boss_hive_guardian` and
    `boss_forge_core`.
  - **Enemy sets D and E.** Documented the nine wired toon and nine wired
    biomech enemies, and added a "Defined but not in a stage" section listing
    the six unwired extras per level, the eight unused blood enemies, the three
    other unwired enemies and the seven bosses no stage references.
  - **Placeholder sprite keys.** Added a section covering `core_sprite_key`
    (`boss_core_warden_core` for every boss except `overseer`), the full
    level 4/5 def -> intended-key mappings (all 30 still borrow earlier-level
    art), and the unwired bosses that borrow hull keys.
  - **Level-specific art.** Documented each level's asset folders, the real
    track art, boss hulls, enemy bullets and pickups, and the fact that the
    bespoke level 4/5 `enemy_*.png` files are present but not referenced by the
    defs. Also noted that the rendered `assets/level{4,5}/boss_bg` layers exist
    but `level_4.tres` / `level_5.tres` have no `boss_backgrounds` list.
  - Refreshed the level reference table, per-level stage/track details and the
    "How to add a level" checklist for the post-HOOK-L4/L5 state.
- No code, data, asset or test edits. No test file added (DOC-3 is docs only).

## Test results observed

- Two whole-suite runs, both reporting the same totals:
  **229 scripts, 875 tests, 874 passing, 1 pending/risky, 29,166 asserts**.
  The first run took 148.112 s; the second took 155.251 s and its exit code was
  explicitly checked as **0**.
  - The one pending test is the pre-existing headless GPU case
    `tests/gpu_fx/test_neon_storm.gd::test_impulse_semantics_match_cpu`
    ("RenderingDevice is not available").
  - `test_results/junit.xml` reports `failures="0"` for 875 tests.
- The import pass created untracked `.import`/`.uid` side files under
  `assets/`, `src/` and `tests/`; they were removed after the runs so the only
  working-tree change is `docs/LEVELS.md` (plus this note).

## What is left

- Nothing for DOC-3. A future ticket can remove the borrowed enemy sprite keys
  once the intended keys are added to `docs/ASSET_CONTRACT.md`, and can wire
  `level_4` / `level_5` `boss_backgrounds` if the rendered `boss_bg` layers are
  meant to overlay their track arenas.

## Assumptions and notes

- The ticket described "boss backdrops (WIRE-10)" as landed. In main the PNGs
  exist (`assets/level4/boss_bg` and `assets/level5/boss_bg`) but neither
  `level_4.tres` nor `level_5.tres` sets `boss_backgrounds`; the document
  states that data state instead of claiming the wiring is present.
- Level 1 has no `order` field, so the `LevelDef` default of 1 applies. Levels
  4 and 5 are reached today with `--level=level_<N>`; a normal 3-sector run
  still plays levels 1-3.
- Stage 3's raw `duration` remains 48.0 while its waves run to 97 s;
  `LevelTrackDef.compose_stage()` recomputes the played duration on the track.
  This is unchanged and still documented.
- No existing test blocked this ticket; the read-only level/stage tests all
  passed unchanged.
