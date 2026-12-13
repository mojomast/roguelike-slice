# BESTIARY-1 progress

## Done

- Added `src/core/bestiary.gd` (`class_name Bestiary`, `extends RefCounted`):
  enemy discovery tracking as pure logic, independent of `Profile`, headless
  safe (no Node tree, no clock, no global RNG).
  - `seen(enemy_id, sector)` records the first sighting only; later sightings
    keep the original sector/order and the call returns `false`.
  - `killed(enemy_id)` increments a per-enemy count; killing an unseen enemy
    registers it first with `UNKNOWN_SECTOR` so no kill is lost.
  - `entry(id)` returns a copy `{id, sector, order, kills}` (or `{}`),
    `entries()` oldest-first, `discovered_count()`, `completion(total_known)`
    clamped to 0..1, and `newly_seen_since(marker)` (marker = discovery-count
    watermark).
  - `to_dict()` / `from_dict()` are tolerant of garbage: non-dictionary data or
    rows are ignored, ints are parsed leniently, and dense orders are restored.
  - `save(path)` / `load(path)` default to `user://bestiary.cfg` via
    `ConfigFile`, and every call accepts an injectable path.
- Added `tests/core/test_bestiary.gd` with exactly the four named tests.

## Tests

- `timeout 600 tools/run_tests.sh -gselect=test_bestiary.gd`
  - 4/4 passing, 44 asserts.
- `timeout 900 tools/run_tests.sh` (whole suite)
  - 1149 tests, 1146 passing, 0 failing, 3 pending.
  - The 3 pending are the pre-existing `tests/gpu_fx/test_neon_storm.gd`
    cases that skip when `RenderingDevice` is unavailable (headless), unrelated
    to this ticket.

## Files

- `src/core/bestiary.gd`
- `src/core/bestiary.gd.uid` (created by the import pass)
- `tests/core/test_bestiary.gd`
- `tests/core/test_bestiary.gd.uid` (created by the import pass)
- `docs/progress/BESTIARY-1.md`

No existing file was edited; wiring into Profile, RunController or the title UI
is left for a later WIRE ticket.

## Assumptions

- `newly_seen_since(marker)` treats `marker` as a discovery-count watermark:
  passing `discovered_count()` taken before new sightings returns those new
  entries. Returned rows are entry dictionaries, matching `entries()`.
- `seen` ignores empty ids and never overwrites an existing sighting.
- `completion` treats a non-positive `total_known` as 0.0 and clamps ratios
  above 1.

## Left

- Wiring (run hooks, HUD/codex panel, profile hand-off) is out of scope here.
