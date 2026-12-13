# ACHV-1: AchievementRules

## Done

- Added `src/core/achievement_rules.gd` (`class_name AchievementRules`,
  `extends RefCounted`), a standalone, data-driven achievement evaluator. No
  platform SDK calls, no scene tree, no autoload access, no clock and no RNG.
- Rule format is plain Dictionaries:
  `{id: String, stat: String, op: ">=" | "==", value: Variant, all_of: Array}`
  (`all_of` optional; a compound rule may also carry its own stat condition).
  The two supported ops are top-of-file consts (`OP_AT_LEAST`, `OP_EQUALS`).
- API: `define(rules)`, `evaluate(stats) -> Array` (each id unlocks at most
  once), `progress(id, stats) -> float` (0..1, the minimum over compound parts),
  `unlocked() -> Array`, `to_dict()` / `from_dict()`, and `invalid_rules()`.
- `define()` drops invalid rules (missing id/stat/value, unknown op, non-dict)
  and records them with a reason for `invalid_rules()`. `to_dict()` persists the
  normalised rules and unlock state; `from_dict()` restores both and ignores ids
  that no longer exist in the rule table.
- Added `tests/core/test_achievement_rules.gd` with exactly the named tests:
  - `test_threshold_rules_unlock_once`
  - `test_compound_rules_need_all_parts`
  - `test_progress_fraction_and_persistence`
  - `test_invalid_rules_are_reported`
- `.uid` files for both new `.gd` files were produced by the Godot import pass
  and are kept for the diff.

## Test results

- Targeted: `timeout 600 tools/run_tests.sh -gselect=test_achievement_rules.gd`
  -> 1 script, 4/4 tests passed, 18 asserts.
- Whole suite: `timeout 900 tools/run_tests.sh`
  -> 310 scripts, 1270 tests, 1267 passing, 3 pending/risky, 0 failing,
  54,445 asserts (722.7 s). The 3 pending tests are
  `tests/gpu_fx/test_neon_storm.gd`, which skip because headless has no
  RenderingDevice; GUT exits 0 for them. Godot printed exit-time ObjectDB /
  resource-leak warnings after the green summary; no test failed.

## Assumptions / notes

- The ticket's read-first list names `src/core/unlock_tracker.gd` and
  `src/core/run_history.gd`; neither exists in this checkout, so the module was
  written only against the spec and the style of the existing `tests/core/`
  suites.
- `define()` resets unlock state so a fresh rule table is a fresh tracker;
  `from_dict()` calls it and then restores the saved unlocks. Persistence of the
  tracker to disk and any UI wiring belong to a later WIRE ticket.
- Missing stat keys count as unmet with progress 0.0. For `==` progress is 1.0
  only on an exact match; for `>=` progress is `clamp(current / value, 0, 1)`,
  and a non-positive threshold that is already met is 1.0.
- No existing files were edited. The first import pass generated 650 untracked
  `assets/**/*.png.import` sidecars and a few out-of-lease `.uid` files; those
  were removed afterwards, leaving only the four leased new files.

## Left

- Nothing outstanding for ACHV-1. Registration, profile persistence and UI
  surfacing are intentionally unwired and belong to the WIRE ticket.
