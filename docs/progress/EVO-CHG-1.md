# EVO-CHG-1

## Done

- Added `docs/evolution/CHARGE_AUDIT.md` with line-cited coverage of the
  WeaponSystem `charge_time` path, visual accent, CombatKit hold ability, related
  lock-on/VFX charge terminology, all requested input and lifecycle interactions,
  conflicts, unified semantics and a compatibility-first migration plan.
- Added `ChargeStageDef` as standalone exported Resource data. Its defaults are
  thresholds 0.25/0.70/1.40 seconds, an overload tier, a 0.12-second perfect
  window, stage-2 overhold decay, and per-stage damage/projectile/pierce/radius/
  heat values. Stage 2 preserves the current ability's three-projectile count and
  0.3 total heat for the future compatibility adapter.
- Added pure, deterministic `ChargeStageModel` with fixed-dt `hold`, Dictionary
  `release`, reasoned no-release `cancel`, auto/manual input modes, stage-change
  return events, inclusive perfect timing, and bounded overhold heat. It uses no
  node tree, global signal, wall clock or random source.
- Added `data/charge/default_stages.tres` and the three Godot-generated `.uid`
  files for the new GDScripts.
- Added exactly the four requested GUT test functions in
  `tests/weapons/charge/test_charge_stage_model.gd`.
- No existing source, data, scene, project, input-map or test file was edited.

## Test results

- `timeout 600 tools/run_tests.sh -gselect=test_charge_stage_model.gd`
  - Passed after the final data change: 4/4 tests, 107 assertions, 0.413 seconds.
  - An earlier run of the initial implementation also passed 4/4 with 107
    assertions.
- `timeout 2400 tools/run_tests.sh`
  - Passed the whole suite with no failures: 532 scripts, 2,263 tests, 2,259
    passing tests, 4 pending/risky tests, 115,934 assertions, 1061.159 seconds.
  - The pending entries are three RenderingDevice-unavailable Neon Storm tests
    and the existing stage-3 chronological-wave pending test.
  - The suite printed its existing unrelated engine warnings, leak warnings and
    six GUT warnings; these did not fail the run and are outside this ticket.
- Godot's import step generated unrelated untracked `.png.import` side files in
  `docs/progress/`; those were removed so the final diff stays inside the lease.

## Left

- No runtime wiring by design. The coordinator's WIRE ticket must select the
  mode, feed effective intent and fixed dt, execute payloads, apply heat once,
  present stage events, and explicitly cancel on swap/modal/typing/pause.
- Legacy `charge_time` WeaponDefs and CombatKit's live HoldAction remain in place
  for the compatibility migration described in the audit.
- Live autopilot and save behavior were not changed. The future wiring must keep
  the audit's legacy-autopilot guardrail and must not serialize transient charge.

## Assumptions

- Stage 3 is the optional overload stage. A release from 1.40 through 1.52
  seconds inclusive is perfect; after that endpoint the same hold decays to stage
  2 and cannot regain overload.
- Overhold heat accrues at 0.15/second and caps at 0.45 so indefinite holding is
  never dominant and the penalty stays bounded.
- In auto-fire mode, dedicated-charge release before stage 1 adds no ability shot
  and leaves the ordinary tier-0 stream enabled. In manual mode, releasing fire
  emits the current stage, including a tier-0 tap.
- `ready_signal` gates returned stage-change cue events, not stage progression.
- No shipped `data/weapons/*.tres` currently sets `charge_time > 0`; the audit
  records the WeaponSystem full-charge branch as dormant outside runtime test
  mutation.
