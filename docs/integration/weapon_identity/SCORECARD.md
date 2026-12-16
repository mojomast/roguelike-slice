# Weapon Identity — evidence scorecard

Reconciliation 2026-12-16. Current release main is `cc649f14`; program base
remains `3fa0b009`. Release #574 and Cel typing fix #575 are merged and the
corrected site/downloads are deployed. Release GUT: 2,472 passing, four pending
on Ubuntu and Windows. New program acceptance is not inherited from that count.

Legend: **U** unknown/pending audit; **S** source exists only; **T** unit checked;
**I** real integration checked; **V** visual evidence; **A** actual listening;
**H** human playtest. A later column never follows automatically from S or T.

| Archetype | Definition | Behaviour | Acquisition | Horizontal | Rail | Evolutions | Modifiers | Audio production/runtime/listening | Visual | Balance | Human |
|---|---|---|---|---|---|---|---|---|---|---|---|
| Thunder Cathedral | S, pending | S | No | No | No | U | U | U / U / U | U | U | U |
| Graviton Well | S, catalog | I operations | No | I fixture; gated | No | T Perihelion mechanics; acquisition pending | U | U / U / U | U | U | U |
| Solar Lance | T, catalog | I | I, real draft/lab | I | I | T mechanics; campaign cards pending | T shared composition | T / I six-hook pair / U | U | U | U |
| Mirror Engine | T, catalog | I | I, real draft/lab | I | I | T mechanics; campaign cards pending | T shared composition | T / I six-hook pair / U | U | U | U |
| Blood Bloom | S, pending | I kill propagation | No | I fixture; gated | No | U | U | U / U / U | U | U | U |
| Orbital Foundry | S, pending | S | No | No | No | U | U | U / U / U | U | U | U |
| Phase Guillotine | S, pending | T movement/retirement | No | I telegraph fixture; gated | No | U | U | U / U / U | U | U | U |
| Singularity Driver | S, pending | S | No | No | No | U | U | U / U / U | U | U | U |
| Storm Harvester | S, pending | I graze discharge | No | I fixture; gated | No | U | U | U / U / U | U | U | U |
| Chrono Fracture | S, catalog | I echo contacts | No | I fixture; gated | No | U | U | U / U / U | U | U | U |
| Prismatic Choir | S, pending | S | No | No | No | U | U | U / U / U | U | U | U |
| Void Anchors | S, pending | S | No | No | No | U | U | U / U / U | U | U | U |

Confirmed initial gaps from pre-program callers: WeaponBuild had no archetype
ownership/snapshot fields; WeaponSystem executes WeaponDefs/Weave rather than
ArchetypeBehaviour; FamilyComposer has no live call in that path. Dedicated
charge still has a compatibility volley adapter and a bot bypass. Existing
campaign report tools disable typing and do not instantiate the real
RunController campaign path; they cannot alone establish a post-Ballet baseline.
Detailed subsystem audits and measured rows will replace U as evidence arrives.

## WI-FINISH continuation (supersedes the earlier table)

The table above records the earlier reconciliation, before WI-FINISH. At
`58aa3a03` all twelve definitions and identity cards are live. The shared
side/rail operation gate passes 155/155 tests (13,450 assertions); real-card
runtime creation, seeded identity offers and the lab admission gate pass 3/3
(437 assertions). These checks do not establish uninterrupted campaign
evolution or demonstration acceptance.

Lifecycle, charge controls, rail operations, six transformations and all-family
layered audio have been integrated. Parent fresh-profile audio/skins/upgrades
verification passes 240/240 (11,328 assertions). Python audio checks pass 20/20;
site checks pass 23/23 and the build/size guard passes. Listening and human
playtesting remain U. Current lease/evidence index:
`docs/progress/WI-FINISH.md`; final producer, acquisition and gameplay-demonstration
acceptance is now integrated. Worker-local evidence is labeled separately there.

Current common status for **all twelve**: validated live definitions, real
identity cards and seeded A/B draft/lab installation; operational side/rail
adapters; all 24 real evolution cards with selected-family eligibility and
single/set runtime configuration; shared transformations and launch-owned lethal
effects; authored audio bank plus bounded live layered audio. These have
integration checks, not merely catalog/source existence. Parent combined
verification: **762/762, 44,904 assertions**. Classic autopilot seeds 0–7 and
determinism also pass unchanged after the classic-shop regression correction.

| Acceptance area | Current evidence | Remaining boundary |
|---|---|---|
| Six live demonstrations | I, 6/6 with 92 assertions; repeated JSON identical | Human experimentation remains U |
| Distinct accepted effects | V, inspected before/after compression, wells, guards, prisms, rays and discharge | Not a visual audit of every possible build |
| Uninterrupted seed-40 campaign | I: two real evolved identities, reflection/charge, physical fork, five tunnel returns, all ten bosses killed, zero Continues | Headless intentional-input evidence; human play remains U |
| Save/resume | I for identities, cards, active slot, complete selected families and exact per-id counts on both builds | Older snapshots use documented defaults |
| Production comparison | I: seeds 7/11/23 all clear; seed-7 repeat matches; seed 11 has one earlier boss escape | Three unique seeds are not statistical balance certification |
| Linux export | Export plus headless autoplay smoke passed; final platform CI green | Human play remains U |
| Web export | V: Chromium at /play/, real opening equip, flight, firing and score progress; zero fatal console errors; final export/smoke CI green | Human play remains U |
| Audio | Production/tool tests and live bounded mixer checked; movie decoded audio measured | Human listening remains U |
| Independent review | All-Astra authorship/testing explicitly recorded | Different-model or human review pending |

Artifacts and methods: `finish_measurements.md`, `docs/progress/WI-CAMPAIGN.md`,
`WI-DEMOS.md`, `WI-IDENTITY-VISUAL.md`, and the committed `evidence/` images.

Delivery: **PR #577**, implementation `00503eac`. Full Ubuntu and Windows CI
each passed **2,735 tests / 151,081 assertions**, zero failures and four existing
pending tests. Linux/Web and Windows builds plus site CI passed. The final
campaign/restore/demo/presentation tests are present in both JUnit reports.
Exact run links and the separately resolved local wall-clock budget failure
are recorded in `docs/progress/WI-FINISH.md`.

## Verified additions in the earlier integration branch

- **Audio production: T for all twelve families.** Independent source review
  and parent rerun: 14 Python tests pass; 374 WAVs and engine-generated import
  sidecars cover the twelve families, modifier/element accents and authored
  evolution/synergy/Overdrive mappings. See
  `docs/progress/WI-AUDIO-PROD-REVIEW.md`. Corrected offline auditions now pass
  parent rerun of 20 Python checks, including all twelve dense mixes: no final
  clipping and at most 24 audible voices. Raw overload is reported separately.
  Runtime mixer parity and listening remain U.
- **Baseline: reviewed with explicit measurement bounds.** Four frozen campaigns
  completed five boss kills and five tunnel returns each; two corrected seed-7
  repeats match. Outcome, attribution and aggregation corrections plus the
  endpoint-completeness amendment passed independent review and 15 tests / 62
  assertions. See `docs/progress/WI-BASELINE-REVIEW.md`. Original v1 overkill is
  an upper bound; v1 rail kills count only the last tunnel. Corrected v2 counts
  145 kills across all five tunnels and still does not claim exact overkill.
- **Regular acquisition: I/V.** Opening choices, Keep, recurring offers,
  active/parked equip, all 28 catalog resolvers, real Tab, JSON Continue,
  power-bar precedence and real tunnel return passed in actual-main tests.
  The affected run passed 1,437 tests / 88,782 assertions. Rendered opening
  selection at 1280×720 is clear above the sector banner. Evidence: WI-ACCESS.
- **Mirror/Solar runtime: I.** Successive-save freshness, lossless RNG JSON,
  ordinary-build modifier persistence, new-rack isolation, real draft/charge/
  reflection/swapping and tunnel tests passed in that affected run. Rail
  moved-reticle/vertical-miss/stationary-sunline checks pass. This is not full
  campaign evolution acquisition, six-demo, balance or human acceptance.
- **Shared composition: I for selected-count/in-flight boundaries.** Canonical
  cache keys, immutable plans and one-copy side/rail differentials passed.
  Immediate lab refresh prevents stale A/B Weave state during hit-stop.
  Old-slot lethal-trigger attribution and transformative archetype modifiers
  remain separate unproven requirements.
- **Weapon Lab: I/V.** Real title entry, editable A/B, production damage,
  pause/edit/Apply/reset/reentry, held-input gating and bytewise campaign save/
  profile/history/replay/bestiary isolation passed. The latest keyboard Enter /
  gamepad A and deck-restoration pass is 5 tests / 79 assertions. Editor and
  arena rendered at 1280×720. Human experimentation and listening remain U.
- **Shared authority expansion: 852 affected tests / 29,461 assertions pass.**
  Real Graviton pull/capture/release/collapse, Chrono accepted echo kills,
  ordinary side-gun launch ownership, Blood Bloom kill propagation, Storm graze
  discharge and Phase telegraph retirement now have causal integration checks.
  The declarative catalog still admits only Mirror/Solar; remaining lifecycle,
  contextual-input and rail-parity work gates public admission. Baseline helper
  restoration separately passes 15 tests / 62 assertions. The earlier full run
  had seven failures and an omitted helper. WI-CONSOLIDATE corrected the card-art,
  classic-draft and dead-turret targeting regressions. Its complete run passed
  2,640 tests with two Neon Reef failures from timed typing docking under a live
  boss. The final transition correction passes 265 typing tests and the isolated
  failing seed, followed by the unchanged eight-seed Neon Reef check; final
  whole-suite CI then passed 2,642 tests on both platforms with one fixture
  failure and four pending. Resume replaced the controlled test pilot with live
  auto-fire input; the isolated fixture correction preserves all assertions and
  adds explicit idle/fire/duplicate checks. All 86 integration tests now pass
  with a fresh profile. Final CI on `0bfdef8f` is green: **2,643 passing,
  zero failing, four existing pending / 144,755 assertions on each of Ubuntu
  and Windows**, plus all 23 static-site tests and site build. Run:
  https://github.com/mojomast/roguelike-slice/actions/runs/49808869450
  Exact evidence and
  independent-review-pending status: `docs/progress/WI-CONSOLIDATE.md` and
  `docs/progress/WI-EFFECT-AUTHORITY.md`.

Initial catalog/source locations were checked directly: four resources under
`data/archetypes`, eight under `data/archetypes_pending`, twelve scripts under
`src/weapons/archetypes/behaviours`. A source-wide caller search finds no live
FamilyComposer or EncounterDirector consumer. ArchetypeLibrary consumers are
limited to standalone behaviour initialization. No means the archetype mechanic
is not in the production acquisition/execution path, not that ordinary guns or
named woven combinations fail to work. Those initial observations describe the
base revision; the implementation/review rows above track subsequent changes.
