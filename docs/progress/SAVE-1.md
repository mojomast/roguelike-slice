# SAVE-1: RunSnapshot

## Done

- Added standalone, headless-safe `RunSnapshot` (`RefCounted`) with snapshot version 1.
- `capture()` records the run seed, sector and rank, starting level and deck, derived mode, pressure, Daily Run date, score, run stats, ordered upgrade ids, current/active route ids, and visited route ids.
- `restore()` rebuilds the deterministic sector map, resolves upgrades through `UpgradeRegistry`, restores route selections and pressure conditions, and rejects unknown ids or inconsistent mode data.
- `sector_rng()` and `rules()` are reproduced from the restored persistent state. The round-trip test compares both, including the next sector RNG sequence.
- Added canonical JSON through sorted dictionary keys and full-precision numbers. JSON numeric values are normalized back to the integer fields used by `RunState`.
- Added validation with named missing-key and wrong-version errors. `restore()` returns `null`, fills an optional caller-provided error array, and updates `RunSnapshot.last_errors`.
- Added `save()`/`load()` with injectable paths and the default `user://run_snapshot.json`.
- Added exactly the four requested GUT test functions, including save/load coverage through a temporary user path.

## Fields not captured

These are not exposed by `RunState`, and this new-files-only ticket cannot add that exposure:

- Current lives live in `GameWorld.lives`. Only the upgrade-derived starting life count can be reproduced through `start_lives()`.
- Power-bar levels, cursor state, capsule count, and buy count live in the player receiver's `PowerBar`, owned by `GameWorld`.
- Fusion discoveries live in `Profile` and `RunController`, not in `RunState`.
- The current draft RNG position is not exposed by `SeededRng`; only its original `seed_value` is public. Sector RNG needs no mutable state because it is derived afresh from `run_seed` and `sector`.
- Type Pew flags/difficulty, draft banishments/rerolls/skip shards, and `RunController.route_modifiers` are controller-owned. Route modifier assignment can be rebuilt from the restored seeded map by the wiring ticket.

## Assumptions

- Snapshots are taken only at a sector boundary. No mid-fight entities, projectiles, health, timers, or player power state are serialized.
- Upgrade ids refer to shipped entries in the default upgrade registry. An unknown id is a validation-time restore error rather than a silently lost upgrade.
- The sector map itself is deterministic and is regenerated from the run seed and starting level; route selection state is stored separately.

## Test results

- `timeout 600 tools/run_tests.sh -gselect=test_run_snapshot.gd`: **4/4 tests passed, 21 assertions**.
- `timeout 900 tools/run_tests.sh`: **288 scripts, 1,149 tests; 1,146 passed, 3 pending, 49,094 assertions; no failures**. The three pending tests are the existing Neon Storm RenderingDevice checks, pending because no RenderingDevice is available headlessly.
- The first targeted compile attempt used unsupported message arguments with GUT's two-argument `assert_eq_deep()`. Those arguments were removed; the next targeted run and the full suite passed.
- No existing test blocked the ticket and no existing test was changed.

## Left

- A later WIRE ticket must invoke capture/load at sector boundaries and reconnect restored state to `RunController`/`GameWorld`. Persisting any controller- or world-owned fields listed above needs a separately contracted exposure change.
