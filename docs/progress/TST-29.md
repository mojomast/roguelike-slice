# TST-29 - Boss data lint

## Done

- Added `tests/data/test_boss_data_lint.gd` (extends `GutTest`, data-only,
  headless-safe) with exactly the three contracted tests:
  - `test_every_boss_def_loads_with_positive_hp`
  - `test_every_boss_sprite_and_core_key_resolves`
  - `test_boss_phases_are_ordered_and_have_patterns`
- The file loads every `data/bosses/*.tres` through `ResourceDirectory.load_all`
  as a `BossDef` and checks:
  - a non-empty `id`, `hp > 0`, at least one phase, `core_radius > 0`;
  - `core_offset` lies inside the authored `size` (half-extents per axis);
  - `sprite_key` and `core_sprite_key` are non-empty and resolve through the
    same `SkinDef.lookup()` art-set lookup the other boss tests use;
  - phase `starts_below` thresholds strictly descend (first phase opens at
    <= 1.0, later phases strictly below the previous one);
  - every phase names a pattern that exists, has a resource path and loads, and
    every included `PatternDef` resource loads.

## Known issue recorded (data not edited)

- `clot_colossus` phase 1 ("Globs", `data/bosses/clot_colossus.tres:45`) declares
  `patterns = Array[PatternDef]([])`. That phase vents through the boss's
  destructible sacs instead of owning a phase-local attack, so it violates the
  "every phase has at least one attack/pattern" rule. Per the ticket this one
  assertion is skipped for that id through the named `KNOWN_ISSUES` const at the
  top of the test; the data was not changed. (The other empty pattern arrays in
  `hive_guardian.tres:55` and `windup_giant.tres:55` are boss *parts*, not
  phases, so they are outside this check.)

## Test results

- Named file: `timeout 600 tools/run_tests.sh -gselect=test_boss_data_lint.gd`
  - `tests/data/test_boss_data_lint.gd`: 3/3 passed.
  - The `-gselect` also matched the older `tests/bosses/test_boss_data_lint.gd`:
    4/4 passed. Combined 7 tests, 7 passing, 1,319 asserts.
- Whole suite: `timeout 900 tools/run_tests.sh`
  - 402 scripts, 1,707 tests, 1,704 passing, 3 pending (the expected headless
    `RenderingDevice` GPU tests), 87,349 asserts, 0 failures/errors
    (`test_results/junit.xml` reports `failures="0"`, no `<failure>` or
    `<error>` elements).

## Assumptions

- "Sprite size" means the authored `BossDef.size` (the logical hull size used by
  the fight code), not the resolved PNG frame size.
- A key counts as resolving when any art set under `data/art/*.tres`, including
  its documented fallback chain, returns a non-empty `SkinDef.lookup(key)` entry;
  shared stand-ins such as `boss_core_warden_core` are therefore accepted.
- No production data, art, scene, project setting or existing test was changed.

## Left

- Nothing for TST-29. A later WIRE ticket can wire the test into any broader data
  lint if needed; no registration edit was made here.
