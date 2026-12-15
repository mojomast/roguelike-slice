# EVO-SIM-1

## Done

- Added `SimPolicy` and nested `SimPolicy.BaselinePolicy`. Baseline delegates card selection to `RunFlowHelpers.autoplay_pick`, returns the rack's active slot, never swaps, and does not install or mutate the offered cards.
- Added `DualWeaponPolicy`. It balances drafts across slot A (boss/single-target) and slot B (crowd), scores shipped `WeaponDef` kinds and upgrade effects, discourages duplicate non-stackable cards and duplicate weapon rewiring across the two builds, and preserves offer-order tie-breaking.
- `wants_swap(state)` is read-only. `try_swap(state)` uses `WeaponRack.can_swap()` and `WeaponRack.commit_swap()` with the caller-supplied `FusionCore` and weave summary. A swap needs a non-empty destination build; boss state selects A, at least three enemies selects B, and boss state wins when both apply. `WeaponRack` supplies the deterministic cooldown schedule.
- Added the separate `tools/campaign_report_policies.gd` entry point. Its default is `baseline`, `--policy=dual` opts into the dual build, seed/sector parsing reuses `CampaignReportLib`, and route/shop/boon decisions use the existing deterministic `greedy_cost` helpers. Draft installation, parked-slot life grants, rack rebinding, weapon rebinding and swapped-rule application follow the production controller flow. The original campaign report and its random default were not edited.
- Added exactly the two named GUT tests and all four Godot UID files for the new scripts.

## Test results

- `timeout 600 tools/run_tests.sh -gselect=test_dual_weapon_policy.gd`
  - 1 script, 2/2 tests passed, 55 assertions, 0 failures.
  - `test_policy_swaps_and_drafts_into_both_slots` passed.
  - `test_baseline_policy_is_unchanged` passed.
- `timeout 2400 tools/run_tests.sh`
  - 532 scripts, 2,261 tests, 2,257 passing, 4 pending/risky, 115,881 assertions, JUnit `failures="0"`.
  - The four pending/risky entries are the existing three RenderingDevice-unavailable Neon Storm checks and the existing intentionally skipped stage-3 chronological-reorder check.
  - The suite emitted its existing UI teardown and exit-leak warnings; no test failed.

## Left

- No live `RunController`, `GameWorld`, `WeaponSystem`, input-map, scene or project registration was changed. A later coordinator-owned WIRE ticket can connect these policies to another driver; the shipped autopilot remains on its pinned baseline path.
- No standalone campaign balance sweep was run. The contract tests cover CLI defaults and validation, policy construction, baseline equality over eight seeds, complementary draft choices, and real rack swap/cooldown behavior.

## Assumptions

- BEAM and RAIL are boss/single-target weapons; CHAIN, MISSILE and RIPPLE are crowd weapons; PROJECTILE stays neutral and is distinguished by the other upgrade effects.
- Draft destination counts determine the next slot, with A winning ties. This alternates builds while still allowing the card score to choose the best complement within each offer.
- Encounter state is supplied by the caller through `rack`, `core`, `time`, `boss_active`, `enemy_count` and `weave_summary`; policies never read clocks or global randomness. Current swap cadence intentionally uses the production rack cooldown rather than adding a second timer.
- The new report keeps non-draft decisions fixed with `greedy_cost` so baseline and dual measurements differ only in draft/swap policy. Existing `tools/campaign_report.gd` behavior is unchanged.
- The Godot import pass generated five unrelated untracked PNG import files in `docs/progress`; those unleased artifacts were removed. No existing source, test, asset or data file was changed.
