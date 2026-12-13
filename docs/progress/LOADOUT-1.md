# LOADOUT-1: Loadout presets

Status: done. New files only; no existing file, autoload, scene or
`project.godot` was touched (the WIRE ticket does the integration).

## What is done

- `src/run/loadout_presets.gd` — `class_name LoadoutPresets extends RefCounted`.
  Standalone named starting-loadout presets with no game-data reads and no Node
  tree, clock or RNG use.
  - Canonical loadout shape: `ship` (StringName, carried through), `weapon`
    (primary weapon StringName id), `options` (int, clamped to
    `0..MAX_OPTIONS`), `modifiers` (de-duplicated `Array[StringName]`).
  - `save_preset(name, loadout)` saves/replaces in save order and drops the
    oldest preset past `MAX_PRESETS` (12).
  - `presets() -> Array[String]` returns names oldest-first.
  - `apply(name, known_weapons, known_modifiers)` validates ids against the
    arrays passed in. Unknown ids are removed and reported under
    `dropped = {"weapon": String, "modifiers": Array[String]}`. The result also
    carries `found` (false for an unknown preset, returning an empty loadout).
  - `rename(old, new) -> bool` keeps the slot's save order; refuses a missing
    old name, an empty new name, or a name already in use.
  - `delete(name)` removes a preset.
  - `to_dict()` / `from_dict(data) -> bool` use a versioned `{version,
    presets:[{name, ship, weapon, options, modifiers}]}` shape. `from_dict`
    rejects (returns false and leaves current presets untouched) non-dictionaries,
    unknown versions, missing/non-array presets, bad names, and badly typed
    fields. JSON-safe Strings are used for ids.
- `tests/run/test_loadout_presets.gd` — the four named contract tests.
- Import pass created `src/run/loadout_presets.gd.uid` and
  `tests/run/test_loadout_presets.gd.uid`; both are kept for the diff.

## Tests and results (run in the sandbox)

Targeted:

```
timeout 600 tools/run_tests.sh -gselect=test_loadout_presets.gd
```

- Scripts 1, Tests 4, Passing 4, Asserts 38, time 0.388s.
- Named tests: `test_save_and_apply_preset`, `test_invalid_ids_are_dropped`,
  `test_presets_persist_round_trip`, `test_cap_drops_oldest`.

Whole suite:

```
timeout 900 tools/run_tests.sh
```

- Scripts 342, Tests 1473, Passing 1470, Asserts 76845, time 736.077s.
- 3 pending/risky: the pre-existing `tests/gpu_fx/test_neon_storm.gd` GPU
  cases, pending because the headless environment reports no
  `RenderingDevice`. The run reported 0 failures and 0 errors (the 3 pending
  are skips), and GUT exits 0 when the failure count is 0.
- Re-ran the targeted file afterwards with an explicit status check:
  `4/4 passed`, `EXIT:0`.

## Assumptions

- Future callers pass known weapon/modifier ids as String/StringName arrays;
  the module never loads `data/weapons` or `data/modifiers` itself.
- `ship` has no known-id array in the requested API, so it is carried through
  unchanged rather than validated.
- Overwriting a saved preset updates it in place, preserving its original save
  order; `MAX_PRESETS = 12` and `MAX_OPTIONS = 8` are exported as consts and
  can be revised by the WIRE ticket if the UI needs different limits.
- `from_dict` replaces the whole set only after every entry validates, so a bad
  save file cannot partially load.

## What is left

- WIRE ticket: load/save these presets (e.g. via `Profile` or a dedicated file),
  populate the title/loadout UI, and feed `apply()` results into the run start.
  No wiring was done here by design.
