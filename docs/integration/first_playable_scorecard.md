# First playable readiness scorecard

Evidence-backed status of the five-sector first playable. Readiness is never
inferred from merged ticket counts or unit tests passing.

- Baseline: main `b328f07` (Dec 13, 2026, 13:51 ET; first taken on `2d8c1cf`). Wiring PRs #409, #410, #411 open, not merged. CI on `09453f9`: GUT 1622 passing, Ubuntu and Windows.
- Statuses: GREEN verified with evidence, AMBER partial, RED demonstrated defect or missing
  required functionality, UNKNOWN insufficient evidence.
- Details and sources: `first_playable_reconciliation.md`, `module_inventory.md`.

| Area | Status | Evidence | Next step |
|---|---|---|---|
| Five-sector campaign completion | RED | `RunState.TOTAL_SECTORS := 3` on main (#411 sets 5, not merged, conflicts with main); levels 4 and 5 not reached in a default run. `run_sim.gd` replays stage_1 only. | Wiring effort 1 (TOTAL_SECTORS=5), then INT-01. |
| Five distinct end bosses | AMBER | Data: Core Warden, Dreadnought, Heart of the Vein, Ink Tyrant, Forge Core in stage_1..5. Only bosses 1 to 3 reachable today. Per-level boss sims exist (`tests/sim/test_level{1..5}_autopilot.gd`, `test_boss_duels.gd`). | INT-01 must reach all five in one run. |
| Boss outcome integrity | RED | Owner policy D-1 (decided): escape clears the sector without boss rewards; final boss must die to win. Main still records a final escape as a win, and #411 would send it into endless with the campaign marked cleared (R-11). | REM-BOSSESC after #411, INT-09. |
| Weapon fusion | AMBER | FusionCore and essence drops are wired (`game_world.gd` `_drop_essence_orb`) and unit-tested. No run-level evidence of time to first fusion. | INT-11 metric. |
| Drafting and route decisions | AMBER | Draft, reroll, banish, skip and route offer are wired in RunController; the route map is covered by `tests/core/test_sector_map.gd`. Not exercised across five distinct levels. | INT-01, INT-03. |
| Economy and shop functionality | RED | ScrapEconomy and ShopInventory standalone on main; #411 wires them through RunMeta (not merged). | #411, then INT-05. |
| Relics, jokers, boons and synergies | RED | RelicInventory, BoonOffer, EffectEngine and ConditionalEffect standalone; no joker module on main (JOK-1 and WIRE-JOK queued in b78). | b78 lands, wiring, INT-04. |
| Clean restart behaviour | UNKNOWN | No in-process restart test. CI reports 94 leaked ObjectDB instances and 8 resources at GUT exit. | INT-02. |
| Profile compatibility | AMBER | `tests/core/test_profile.gd` exists. No schema version in Profile; no legacy or malformed fixtures. | INT-06, then R-07. |
| Art integration | AMBER | Levels 1, 3, 4, 5 have tracks and boss backdrops. Level 2 lacks track, boss backdrop and HUD; levels 2 to 5 lack HUD. Not checked in a graphical runtime. | WIRE-16, HUD-L2..L5, INT-08. |
| Music integration | RED | Crimson Vein plays the Iron Lattice stage track (R-01). No level has boss_music; all use shared boss.tres. | b78m, WIRE-MUSBOSS, blood/flesh stage cue, INT-08. |
| Performance | UNKNOWN | No frame-time measurements. Headless CI only. | Needs graphical hardware run. |
| Graphical verification | UNKNOWN | 0 modules verified in a graphical runtime. | Human or GPU capture pass. |
| Human playtesting | UNKNOWN | No recorded playtest of the current build. | Owner or tester session after wiring lands. |
| Export readiness | AMBER | Windows export plus short smoke run passes in CI. No five-sector autoplay, renderer matrix or exit-status check. | Release validation ticket after INT-01. |
| Remaining integration debt | RED | 64 of 260 modules standalone on `b328f07`; about 32 once #409, #410 and #411 land. #410/#411 need a rebase (R-09); duplicate wiring to resolve (R-08, R-10). | Four wiring efforts; inventory regenerated after each lands. |
