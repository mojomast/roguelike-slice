# DOC-6: sync LEVELS.md with main (levels 2-5)

## Done

- Read `AGENTS.md`, `docs/LEVELS.md`, `data/levels/level_2.tres` to
  `level_5.tres`, `data/stages/stage_2.tres` to `stage_5.tres`, every staged
  boss def, the four level art sets and key maps, the VFX defs, all three
  level tracks and the level 2-5 asset folders. `git log --oneline -200` has
  only the single squashed `base` commit, so every claim was checked against
  the code, data and art on disk rather than PR titles.
- Updated `docs/LEVELS.md` for the post-HOOK/HOOK-L4C2/HOOK-L5B2/BOS-core
  state:
  - Added a **Shared art for levels 2-5** section with the per-level hit VFX
    strip table (six keys, frame counts, sizes, the `VfxDef`s that use them),
    the level-specific strip generators, the `hit_flash` fallback gap on level
    2, and level 3's `blood`/`blood_dark` gore.
  - Added the **boss phase poses and core sprites** table: each staged boss's
    hull strip and pose names, plus its core key. Documented that level 2's
    3-pose hulls resolve as one frame because `hardsurface_pixel` uses
    `audition_keys`, and that its shared core is unresolved; level 3 resolves
    the shared core through the one-frame level 1 fallback; levels 4/5 use
    their own six-frame cores.
  - Corrected level 3: the first 30 waves keep stage 2's time/count/path
    skeleton but 29 swap to blood enemies (`weaver` at 25.0 s is the only
    stage 2 id left), 18 extra blood waves run 55-97 s, the array is not
    chronological (the director sorts), and the wired enemy list is 22, not 27.
  - Corrected level 4: the first 30 slots keep stage 2's timing/path values but
    every enemy is toon; 24 more waves run 55-145 s; the wired set is 15 toon
    ids plus `dart`/`weaver`/`spinner` (18, not 19 + nine). `boss_backgrounds`
    is now set, and the authored `enemy_<id>.png` files are referenced.
  - Corrected level 5: 15 biomech enemies are wired (not nine), and
    `boss_backgrounds` is now set.
  - Reduced "Defined but not in a stage" to the three unused enemies and seven
    unwired bosses; all level 4/5 and blood enemies are now wired.
  - Rewrote "Borrowed sprite keys": level 4/5 defs now use their own
    `enemy_<id>` keys; the 16 level 3 blood extras still borrow earlier keys.
    Corrected the unwired-boss hull/core statement and kept `boss_aneurysm` as
    a documented contract row.
  - Added an **Open items** section for the remaining gaps (stage 5's copied
    stage 2 opening waves, level 2 boss art, the unused smoke strip, level 3's
    unreferenced bespoke PNGs, level 3's one-frame shared core, and the
    stage 3/4 data hygiene).
  - Updated the "How to add a level" contract-row step for the level 4/5 own
    keys and six-frame cores.
- No code, data, asset or test edits. No new test file (this is a docs ticket).

## Test results observed

- `timeout 900 tools/run_tests.sh`, run twice:
  - 273 scripts, **1117 tests, 1114 passing, 3 pending**, 44,470 asserts.
  - The 3 pending tests are the pre-existing
    `tests/gpu_fx/test_neon_storm.gd` cases whose `RenderingDevice` is
    unavailable headless.
  - The second run captured `EXIT:0`; `test_results/junit.xml` reports
    `failures="0"` for 1117 tests.
- The Godot import pass created 657 untracked `.import` / `.uid` side files;
  they were removed with `git clean` so the final tree has only the two
  assigned docs changes.

## What is left

- Nothing for DOC-6. The open items written into `docs/LEVELS.md` belong to
  follow-up art/data tickets (level 2 boss pose/core/hit-flash/capsule/needle
  art, stage 5's copied opening waves, level 3's borrowed enemy keys, and the
  unused smoke strip).

## Assumptions and notes

- Art-resolution claims were verified with a temporary headless Godot lookup
  through `SkinLibrary` on the four level art sets: level 2's
  `boss_core_warden_core` is missing; level 3 resolves it to
  `assets/level1/bosses/boss_final_core.png` (one frame); the four level 4/5
  cores resolve to their own 318x53 six-frame strips; and all six VFX strips
  resolve with 4/8/10/3/6/6 frames. The temporary script lived in `/tmp` and is
  not part of the repository.
- The stage 3/4 prefix claims were checked by parsing each `WaveDef`
  subresource and comparing every time/count/interval/formation/path field to
  `stage_2.tres`; stage 5 was checked for a same-time, same-enemy match for all
  30 stage 2 waves.
- `tools/run_tests.sh` regenerates the untracked import side files on every
  run, so the cleanup above is repeated after the final green run.
