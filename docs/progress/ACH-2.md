# ACH-2: BloodMilestones

## Done

- Added `src/run/blood_milestones.gd`, a self-contained `RefCounted` with no
  scene wiring, signals, autoload access or RNG.
- The fixed milestone table is data at the top of the script:
  - `First Blood`: 1 litre
  - `Red Tide`: 25 litres
  - `Crimson Flood`: 100 litres
  - `Gib Collector`: 250 gibs
- `update(summary)` accepts a GoreStats-style `{blood_litres, gibs}` dictionary
  and returns only newly unlocked names. Unlock state is per instance and each
  milestone reports once until `reset()`.
- `unlocked()` returns a copy of the unlocked names in milestone order;
  `reset()` clears them for the next run.
- Added `tests/run/test_blood_milestones.gd` with exactly the named tests:
  - `test_milestones_unlock_at_their_thresholds`
  - `test_milestones_reset_each_run`
  - `test_milestones_do_not_touch_gameplay`

## Test results

- Targeted: `timeout 600 tools/run_tests.sh -gselect=test_blood_milestones.gd`
  - 1 script, 3 tests, 3 passing, 15 asserts.
- Whole suite: `timeout 900 tools/run_tests.sh`
  - 167 scripts, 663 tests, 663 passing, 0 failing, 15219 asserts.
  - Godot printed exit-time ObjectDB/resource-in-use warnings after the green
    summary; no test failed.

## Assumptions / notes

- The prompt named `src/run/gore_stats.gd` and
  `tests/run/test_gore_run_stats.gd` as read-first references, but neither file
  exists in this base checkout. I therefore implemented only against the summary
  shape given in the ticket (`blood_litres` and `gibs`) and followed the style of
  the existing `tests/run/` tests.
- Missing summary keys count as zero. Once unlocked, a milestone remains unlocked
  even if a later partial summary is lower; this matches cumulative run stats.
- The first Godot import generated untracked `assets/**/*.png.import` sidecars
  and unrelated `.uid` files. Those generated out-of-lease files are removed after
  the test runs. Godot also generated `src/run/blood_milestones.gd.uid`; because
  the ticket's explicit file lease names only the test `.uid`, that source-script
  sidecar is treated as out-of-lease and removed too.

## Left

- Nothing outstanding for ACH-2. Presentation or persistence of milestone
  unlocks is intentionally unwired and belongs to a separate ticket.
