# VFX-ALLOC: pooled VFX replay allocates nothing

## What is done

- Added `tests/vfx/test_vfx_pool_alloc.gd` with the two contract tests:
  - `test_thousand_plays_allocate_nothing` — builds a `VfxBus` the same way
    `tests/vfx/test_vfx_bus.gd` does, prewarms one def, settles one-time lazy
    caches with a single warm-up play, snapshots
    `Performance.OBJECT_COUNT`, plays the def 1000 times in batches (awaiting
    a few process frames per batch so instances tick/steal at `max_alive`),
    then asserts the object count drifted by at most 8 and that the pool never
    grew past `max_alive`.
  - `test_stale_handles_after_churn_are_noops` — repeats the 1000-play churn,
    then calls `set_param`/`stop` on the very first (now stale) handle and
    asserts it is a no-op: `created` and `total_alive` are unchanged and a
    fresh handle still resolves. GUT's error tracker auto-fails the test if
    those stale calls raise an engine error.
- Test def: `respawn` (ring + glow_sprite). It has `pool_size == max_alive == 2`,
  so after prewarm the pool can satisfy any number of plays by stealing the
  oldest instance. That isolates per-play allocation from the one-time growth a
  pool is allowed to do (prewarm only builds `pool_size`, so a def with a larger
  `max_alive` would legitimately create instances on first saturation).

## Measured numbers

Full run of `test_vfx_pool_alloc.gd` (stable over 3 consecutive runs):

```
baseline=2368 final=2371 drift=+3 peak_pool=2 max_alive=2 created=2
```

So no per-play allocation was observed on main; the first test passes normally
(not pending). Measured drift +3 is well inside the tolerance of 8.

## Tests run

All headless via `timeout 600 tools/run_tests.sh -gselect=<file>.gd`:

| File | Tests | Passing | Asserts | Time |
|---|---|---|---|---|
| `test_vfx_pool_alloc.gd` | 2 | 2 | 12 | ~1.9s |
| `test_vfx_bus.gd` | 8 | 8 | 17 | ~0.6s |
| `test_asset_contract.gd` | 4 | 4 | 455 | ~0.8s |
| `test_level_one_art.gd` | 16 | 16 | 526 | ~1.6s |

The full GUT suite was not run in this sandbox (per the velocity test rule);
GitHub CI on ubuntu/windows is the full-suite gate (AC-099).

## Assumptions / notes

- No new sprite keys were added, so `docs/ASSET_CONTRACT.md` and
  `data/art/level1_keys.tres` are unchanged; the two contract tests were still
  run as required.
- No `src/` change was needed: the pool does not allocate per play, so the
  first test is not pending.
- `.uid` file for the new test is kept
  (`tests/vfx/test_vfx_pool_alloc.gd.uid`).
- The repo's import pass created unrelated untracked `assets/**/*.import` and
  `.uid` artifacts; they were left untouched and are not part of this change.

## What is left

- Nothing on this ticket. AC-099 depends on the CI full suite.
