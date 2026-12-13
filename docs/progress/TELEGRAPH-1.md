# TELEGRAPH-1: boss attack warning planner

## Done

- Added `src/boss/telegraph_planner.gd` (`class_name TelegraphPlanner`,
  `extends RefCounted`).
  - `static func plan(attacks: Array, difficulty: float) -> Array` returns one
    `{attack_id, warn_at, warn_len, style}` entry per attack.
  - Per-kind base lead in `LEAD_BY_KIND`, fallback `DEFAULT_LEAD`, floor
    `MIN_LEAD`; difficulty (clamped 0..1) lerps the lead toward `MIN_LEAD`.
  - `warn_at` is clamped to `>= 0`, and `warn_at + warn_len` always equals the
    attack time (the warning ends when the attack fires).
  - Telegraphs whose starts are closer than `MIN_GAP` are staggered by moving
    the later one earlier until it is `MIN_GAP` before the earlier start. Moving
    earlier only grows the lead, so the `MIN_LEAD` floor stays satisfied. When
    there is no room before `t=0`, the later entry is clamped to 0 and marked
    `style = "combined"`.
  - No clock, RNG, node tree or asset paths; deterministic and headless-safe.
- Added `tests/boss/test_telegraph_planner.gd` with exactly the named tests:
  - `test_every_attack_gets_a_warning`
  - `test_warning_lead_scales_with_difficulty`
  - `test_overlapping_telegraphs_are_staggered`
  - `test_never_before_zero`
- Godot generated the two new `.uid` files; they are kept.

No existing files were edited. No assets, data or scenes touched.

## Test results

Targeted run:

```
timeout 600 tools/run_tests.sh -gselect=test_telegraph_planner.gd
```

- Scripts: 1
- Tests: 4
- Passing: 4/4
- Asserts: 53
- Result: all passed.

Whole suite:

```
timeout 900 tools/run_tests.sh
```

- Scripts: 358
- Tests: 1541
- Passing: 1538
- Pending/risky: 3
- Asserts: 82705
- Failures: 0
- Result: all tests passed (the 3 pending are the pre-existing
  `tests/gpu_fx/test_neon_storm.gd` GPU-only cases that report
  "RenderingDevice is not available" headless).

GUT exits 0 when `get_fail_count() == 0`, so the whole suite is green.

## Left

- Nothing in this ticket. Wiring the planner into `BossBrain`/the VFX telegraph
  is a later WIRE ticket; this module is standalone by contract.

## Assumptions

- `style` uses the attack `kind` for normal warnings (or `DEFAULT_STYLE` when
  the kind is empty), and `"combined"` only for unfixable overlaps.
- Lead values in `LEAD_BY_KIND` (`beam`, `sweep`, `burst`, `summon`) are
  starting points; they are constants at the top of the module and can be tuned
  without touching the algorithm.
- Staggering the later telegraph earlier (per the ticket wording) is preferred
  over moving it later; this keeps every warning at or above `MIN_LEAD` lead.
- Malformed attack entries (non-dictionaries) are ignored; a missing `t`
  defaults to 0 and a missing `id` to the empty string.
