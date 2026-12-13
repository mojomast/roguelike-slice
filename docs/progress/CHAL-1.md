# CHAL-1 — Weekly challenge module

## Status: done

- Added `src/core/challenge_def.gd` (`ChallengeDef`, extends `Resource`):
  `id`, `title`, `description`, `modifier_ids: Array[String]`, `pressure`,
  `goal: Dictionary` (`kind` + `value`), `reward_text`, plus `goal_kind()`,
  `goal_value()`, `is_valid_goal()` and the four goal-kind constants.
- Added `src/core/challenge_library.gd` (`ChallengeLibrary`, extends `RefCounted`,
  all-static):
  - `TABLE` is the single data table at the top: 10 challenges (first_contact,
    iron_will, high_roller, clean_sweep, glass_route, bullet_dodger,
    hive_breaker, marathon, untouchable, storm_runner).
  - `all()` builds fresh `ChallengeDef` instances from that table.
  - `for_date(yyyymmdd:int)` computes the ISO week (Hinnant civil-date math, no
    clock call) and picks a roster index from a copied 32-bit FNV-1a hash of the
    year's `W01` key plus the global ISO-week ordinal (`thursday_days / 7`).
    Same ISO week -> same challenge; each week boundary advances the index.
  - `evaluate(def, run_stats)` returns `{done: bool, progress: float 0..1}`.
- Added `tests/core/test_challenge_library.gd` with exactly the four named tests.
  Godot created `.uid` files for all three new `.gd` files; they are kept.

## Goal semantics (run_stats contract)

| kind | run_stats keys (first match wins) | done when |
|---|---|---|
| `reach_sector` | `reached_sector`, `sector` | value reached |
| `no_lives_lost` | `lives_lost`, `deaths` | lost <= value |
| `score_at_least` | `score` | score >= value |
| `win_without_option` | `won`/`victory`, `options_used`/`options` | won and options <= value |

`progress` is clamped to 0..1 and is 1.0 when `done` is true. An unknown
`kind` returns `{done: false, progress: 0.0}`.

## Test results (seen locally, Godot 4.8, headless)

- Targeted: `timeout 600 tools/run_tests.sh -gselect=test_challenge_library.gd`
  - 4/4 tests passed, 153 asserts (test_same_date_same_challenge,
    test_week_boundary_changes_challenge, test_goal_evaluation,
    test_modifier_ids_exist).
- Whole suite: `timeout 900 tools/run_tests.sh`
  - 288 scripts, 1149 tests, 1146 passing, 3 pending/risky (GPU-only
    Neon Storm tests, RenderingDevice unavailable headless), 49226 asserts.
    No failures/errors.

## Assumptions / notes

- The roster lives in code (the ticket asks for a data table at the top), so no
  `.tres` files or `data/` changes were needed; `test_modifier_ids_exist` loads
  every referenced `data/modifiers/<id>.tres` to prove the ids exist.
- Modifiers/pressure are data only here. Nothing is wired into a run, title or
  end screen; a later WIRE ticket does that. No existing file was edited.
- `for_date` deliberately advances by the ISO-week ordinal rather than hashing
  the full week string alone, so two adjacent weeks can never land on the same
  challenge while the hash still sets the per-year offset.
- Build/run noise: Godot's import pass creates many untracked `.import` files for
  existing art and `.uid` files for some pre-existing scripts. Those were removed
  again; only the CHAL-1 files are new in the working tree.

## Left

- Nothing for CHAL-1. Wiring into UI/run flow is out of scope.
