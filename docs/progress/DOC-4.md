# DOC-4: sync BACKLOG.md with what is on main

## Done

- Read `AGENTS.md`, `BACKLOG.md`, `docs/LEVELS.md`, `data/levels/level_4.tres`,
  `data/levels/level_5.tres`, `src/vfx/` and the level 4/5 and VFX progress
  notes, then checked the claims against the code and data on disk.
- Updated the `LVL-4` and `LVL-5` index cells and section statuses from `todo` to
  `partial`, listing what is merged and what is still open:
  - Merged: the level/art/palette/tint/stage/track resources, all eight 2048 px
    track segments with four art layers each (ART-L4A-D / ART-L5A-D), the nine
    stage enemies, both bosses and their sprites, the enemy bullets, the
    capsule/medal/bomb pickups, and the stage hooks (HOOK-L4, HOOK-L5).
  - Open: every level 4/5 stage enemy still uses a stand-in sprite key because
    the intended keys are absent from `docs/ASSET_CONTRACT.md` (the rendered
    `enemy_*` PNGs are therefore not drawn); six more authored enemies per level
    (ENM-L4D/E / ENM-L5D/E) are not placed in the stage; the four level 4/5
    bosses share the `boss_core_warden_core` core sprite; the rendered
    `boss_bg/` backdrops are not wired into `LevelDef.boss_backgrounds`;
    `stage_5` keeps the copied `stage_2` opening waves because the read-only
    `test_stage_5_waves_name_known_enemies` pins them; neither track carries set
    pieces.
- Updated the `VFX-15` index cell and section status from `todo` to
  `partial (reviewed)`. The compute path, shader, CPU fallback, bench and the
  three named tests are merged, and `docs/progress/VFX-15-REVIEW.md` is an
  independent review. Still open: the T4 1080p run and captures, the hardware
  parity test, and the review's S2/S3/S4/S5/S6/S7/S8 should-fix items.
- Fixed other status cells plainly contradicted by merged code and progress
  notes: `LVL-2` ("In review" -> "Done"), `VFX-05`, `VFX-08` and `VFX-11`
  (`partial` -> `done` with their landed scope), `VFX-13` (`todo` -> `done`,
  including VFX-13B's main-scene hookup), the stale `HOOK-3` and Batch 13
  bullets, `SPP-1` and `SPP-2` (`review` -> `done (#138)` / `done (#175)`), and
  the stale "Remaining" lists on VFX-03, VFX-04, VFX-06 and VFX-10.
- Added no other files. `git clean -fd` removed the untracked `.import` and
  foreign `.uid` files the Godot import pass generated; no new `.gd` files were
  added, so no new `.uid` files belong in this diff.

## Test results observed

- `timeout 900 tools/run_tests.sh`, run twice (before and after the BACKLOG
  edits were finalised):
  - 233 scripts, **904 tests, 903 passing, 1 pending**, 29,469 asserts on the
    first run (293.998 s); the second run reported 904 tests and 0 failures in
    the JUnit summary.
  - The single pending test is the existing
    `tests/gpu_fx/test_neon_storm.gd::test_impulse_semantics_match_cpu`
    ("RenderingDevice is not available"), expected in a headless sandbox.
  - Exit-time `ObjectDB instances leaked` / `resources still in use` warnings
    are pre-existing engine shutdown noise; there were no failures.
- `git status --short` after cleanup: only `BACKLOG.md` modified and this new
  progress note.

## What is left

- Nothing for DOC-4 itself. The open items listed in the updated rows belong to
  follow-up data/art/VFX tickets (asset-contract rows for the level 4/5 enemy
  keys, boss core sprites, boss backdrop wiring, the remaining authored enemies,
  and the T4 GPU capture plus the VFX-15 review fixes).

## Assumptions and notes

- `git log --oneline -150` contains a single squashed `base` commit, so the PR
  titles cited in the index (`#138`, `#175`, and so on) could not be re-read
  from git history. Status was synced against the code, data and progress notes
  on disk, using the existing index PR notes where a PR was already cited.
- A level is marked `partial` rather than `done` because the level plays end to
  end but still draws stand-in enemy sprites, lacks the boss backdrop wiring and
  leaves six authored enemies unused.
- `VFX-15` is `partial`, not `done`, because no `RenderingDevice` exists in this
  sandbox and the T4 capture has not run; the independent review also lists
  should-fix items that are still open.
- The `tests/` files were read only; none were edited, skipped or weakened.
