# WI-CONSOLIDATE — regression fixes and branch delivery

Owner: Astra, direct implementation per user. Independent review pending.
Request: fix the outstanding failures, commit and push the program branch.
Status: regression delivery verified and pushed; Ubuntu/Windows CI green.

## Contract

Consolidates the existing WI program handoffs on `gameplay/weapon-identity`.
Owns regression corrections in `src/upgrades/upgrade_registry.gd`,
`src/core/run_state.gd`, `src/run/run_variety.gd`, `data/art/level1_keys.tres`,
and (if causal diagnosis requires it) `src/player/autopilot.gd` and
`src/weapons/modifiers/legacy_layer_bridge.gd`. Shared contract changes are
documented in ARCHITECTURE.md. Owns this note, the BACKLOG entry,
`docs/FREEPLAY.md`, the program QUEUE/SCORECARD delivery reconciliation and the
final regression-status reconciliation in `docs/progress/WI-EFFECT-AUTHORITY.md`.

Named unchanged checks: `tests/levels/test_level_one_art.gd`,
`tests/player/test_autopilot_v2.gd`, `tests/sim/test_level2_autopilot.gd`,
`tests/sim/test_level2_boss_defeats.gd`, `tests/sim/test_run_sim.gd`.
New causal regressions may live in `tests/run/test_classic_identity_drafts.gd`
and `tests/player/test_autopilot_weapon_reach.gd` (+ engine-generated UIDs).
Also run touched-folder checks and the complete GUT suite, inspect import and
script diagnostics, and run the weapon-audio Python checks.

Done for delivery: diagnosed failures corrected without weakening existing
tests; exact local results recorded; all program source/assets/imports/UIDs and
handoffs committed and pushed. CI and independent review status must remain
explicit. Incomplete P1–P5 feature acceptance remains tracked by the expansion
contract and must not be represented as completed by a green regression suite.

## Initial findings

The prior broad run failed seven tests, two now fixed by the authority work.
Remaining: level-1 contract keys (12 unresolved paths), classic seed-1 campaign,
seed-7 Dreadnought (two assertions), and classic first-draft identity. The
baseline-helper omission in that verification copy has been corrected.
Existing failing tests are unchanged.

## Causal corrections

- Art probe found exactly two missing keys, each requested by six HUD layouts:
  `card_icon_archetype_mirror_engine` and `card_icon_archetype_solar_lance`.
  The level-1 key map now aliases these to shipped ricochet/wide-laser art.
- Classic drafts filter mechanic-identity cards before sampling, including
  rarity-boosted routes. A new regression compares 12 seeds across all five
  sectors to a registry containing only the pre-identity pool; live campaign
  identity offers are checked separately.
- Existing draft/art/core/run/upgrades/skins checks passed **624/624, 35,002
  assertions** in 52.671 s (`wi-consolidate-drafts-art.log`). Diagnostics later
  exposed an invalid unqualified `RouteNode` reference in the new draft test;
  that script was skipped, so this run is not complete acceptance. Corrected
  it to `RunState.RouteNode`; the first consolidation full run was stopped on
  discovering the same parse failure and will be rerun with every script loaded.
- A live seed-7 trace confirms the Dreadnought stall. BossPart deliberately
  retains dead hitboxes; the autopilot previously selected the first unarmored
  one even when its part was dead. Targeting now requires `is_damageable()`.
  The new real-boss regression destroys each exposing turret and checks aim
  advances to the surviving turret, then the exposed core.

## Site content contract amendment

The unchanged site extractor test failed because the two new admitted identity
cards increased the shipped UpgradeDef count from 116 to 118. This ticket now
owns `tools/site/test_extract_data.py::test_loadouts_fusions_and_balance_quote`
for that intentional content-count update and explicit Mirror/Solar row checks.
Retain every other assertion. Named checks: both site Python test files, site
build and Pages-size guard. The 15 existing site UI checks already passed.

## Targeted verification

- Classic draft regression: **2/2 tests, 122 assertions**, 0.589 s; no skipped
  script or parse/compile diagnostic (`wi-classic-draft-regression.log`).
- Existing autopilot v2 after the draft correction (before the targeting
  correction): **3/3, 12 assertions**, 604.796 s. All seeds 0–7 win and the
  repeated seed remains deterministic (`wi-autopilot-draft-fix.log`).
- Real-boss targeting regression: **1/1, 6 assertions**, 0.648 s.
- Existing eight-seed Dreadnought defeat test after targeting correction:
  **1/1, 3 assertions**, 161.767 s (`wi-boss-target-sim-complete.log`). The
  earlier foreground attempt timed out; this completed rerun is the evidence.
- Audio tools: **20 Python tests passed**, 164.399 s.
- Site: **8 extractor + 15 UI tests passed**; build succeeds; Pages guard
  passes at **172 files / 23,507,271 bytes**.
- Source-tree import has no script/parse/compile/load diagnostics. Godot still
  reports the two-instance / one-resource shutdown diagnostic also seen in the
  unchanged baseline probe.

The complete local run used the source tree itself with all baseline tools
present (`wi-consolidate-full-final.log`). Its result and the subsequent CI
corrections are recorded below.

## Boss-typing transition regression amendment

The complete source-tree run finished with **2,640 passing, two failing, four
pending / 2,646 tests**, 144,737/144,739 assertions in 2,115.38 s. All original
failures are corrected. Both new failures are the tracked Neon Reef seed-2
run (fixture index 1): live death tracing proves all three deaths happen in
TypingDirector.RUNNING with the neutral dock intent. Boss typing retained
ordinary escorts; they can fire after the pre-step bullet cancellation or
collide with a ship that cannot move. The target correction changes when this
existing transition hazard is encountered.

Further segment-id tracing corrected that diagnosis: the active segment is
`l1_time`, not a boss phase. Gatekeeper is still alive when timed typing takes
control, and it keeps firing at the docked ship. An attempted escort cleanup
passed its unit checks but did not change the failing seed; it was removed.

This ticket additionally owns `src/typing/typing_director.gd` and new
`tests/typing/test_typing_time_boss_deferral.gd` (+ UID), plus architecture
documentation. Defer timed segments while either boss is alive, preserving the
pending segment index and ordinary boss-phase typing. Resume the pending timed
segment after the boss retires. Named checks: the new regression, all typing
tests and the unchanged `tests/sim/test_level1_autopilot.gd`.

Deferral verification: **265/265 typing tests, 33,157 assertions**, 31.729 s,
with no script/parse/compile/load diagnostics (`wi-typing-deferral.log`). The
isolated previously failing real-level seed now defeats Gatekeeper and Core
Warden with **3 lives, 0 deaths, 184 kills**, ending at tick 11,290
(`wi-level1-deferred.log`). The unchanged eight-seed Neon Reef rerun now passes
**2/2 tests / 2 aggregate assertions** in **165.403 s**: every seed survives and
defeats both bosses (`wi-level1-deferral.log`).
The final whole-suite result for this transition fix was deferred to CI;
the earlier failing complete run is not represented as green.

## Branch delivery

Committed and pushed to `origin/gameplay/weapon-identity`:
- `13bcd1e5`: weapon audio bank and deterministic audition tooling.
- `e976ff59`: Weapon Lab, live equipment/runtime integration and regressions.

Remote SHA was verified as `e976ff5909f8cd5f1e68ff50181d6ff187dd079c`.
Full Ubuntu/Windows and static-site CI was explicitly dispatched on that code
revision: https://github.com/mojomast/roguelike-slice/actions/runs/49801555427
Initial status at this handoff: running; completed result and correction below.
Independent review and remaining expansion
acceptance remain pending. Temporary import sidecars generated for unrelated
art by the local verification run were removed; program audio imports and all
new script UIDs are committed.

## CI restore-fixture amendment

Run 49801555427 completed on both Ubuntu and Windows with **2,642 passing,
one failing, four pending / 2,647 tests**, 144,750/144,751 assertions. Static-site
CI passed. The only failure is the snapshot no-phantom-counter assertion in
`tests/integration/test_weapon_identity_campaign.gd`.

Reproduced locally with a fresh `XDG_DATA_HOME`: **6/7 tests, 61/62 assertions**
(`wi-ci-restore-before.log`). `_start_resumed` deliberately creates a new live
HumanIntent, following the default auto-fire setting. The fixture replaced the
original intent with a controlled Pilot before capture, but omitted that step
after resume. Its first resumed tick therefore fires legitimately in CI; local
saved auto-fire settings masked the test isolation bug.

This amendment owns only that existing test's
`test_snapshot_restores_two_archetypes_without_duplicating_output` fixture and
assertions. Restore controlled input after resume, retain every existing
assertion, and additionally prove the stored capture survives idle and produces
exactly one counter on explicit fire, with no repeat from an empty store.
Named checks: this file and all `tests/integration/` under a fresh user-data
directory, then the full Ubuntu/Windows CI suite on the pushed correction.

Fresh-profile verification after the fixture correction: **86/86 integration
tests / 733 assertions** across 15 scripts in 16.973 s, with no script/parse/
compile/load or assertion diagnostics (`wi-ci-integration-final.log`). The
baseline shutdown resource diagnostic remains. Full CI rerun follows the push.

## Final CI acceptance — 2026-12-16

Commit `0bfdef8f63db53f68128cfe3e98e28fd7540b23b` is pushed to
`origin/gameplay/weapon-identity`. Full CI succeeded:
https://github.com/mojomast/roguelike-slice/actions/runs/49808869450

| Job | Result |
|---|---|
| Ubuntu GUT | 616 scripts, 2,643 passing, 0 failing, 4 pending; 144,755 assertions; 911.987 s |
| Windows GUT | 616 scripts, 2,643 passing, 0 failing, 4 pending; 144,755 assertions; 1,821.671 s |
| Static site | 8 extractor + 15 UI tests and site build passed |

Complete job logs contain no script/parse/compile/load or failed-assertion
diagnostics (`wi-consolidate-ci-final.log`). The four existing pending tests are
three GPU RenderingDevice checks unavailable headless and the documented stage-3
wave-order check. All diagnosed consolidation regressions are resolved.

The source tree was clean after generated-import cleanup. This final handoff
changes documentation only. Independent review, P1–P5 expansion acceptance,
listening and human playtesting remain pending under their existing contracts.
