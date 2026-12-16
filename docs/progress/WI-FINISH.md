# WI-FINISH — completion integration

Base `9bfdddc7`; separate `astra/wi-finish` worktree. Another agent owns merging
earlier work. Four user-requested Astra worker leases are in `finish_contract.md`.
All-Astra implementation/testing remains independent-review pending.

## Delivery — PR #577

Implementation and integrated acceptance are complete. PR:
https://github.com/mojomast/roguelike-slice/pull/577

Verified implementation `00503eac98c1e5b853ce94b0266987d82b9e05e2`:
Ubuntu and Windows each passed **2,735 tests / 151,081 assertions**, zero
failures, with four existing pending tests. JUnit confirms all final campaign,
restore, demonstration and presentation tests were collected on both platforms.
No script/parse/compile/load or ignored-script diagnostics were found.

- Tests/site: https://github.com/mojomast/roguelike-slice/actions/runs/49912046071
- Linux/Web export and browser smoke: https://github.com/mojomast/roguelike-slice/actions/runs/49912045998
- Windows executable build: https://github.com/mojomast/roguelike-slice/actions/runs/49912046145

The final CI browser screenshots show flight, firing and score progression at
`/play/`; zero fatal console diagnostics. Deployment/release-attachment jobs
were correctly skipped for the PR. Human listening/playtesting and independent
different-model/human review remain open evidence categories.

The local full run hit a wall-clock level-3 budget assertion (23.1 s against
20 s), then was stopped after both clean CI suites passed. The unchanged
timing test subsequently passed alone: **1/1, two assertions, 10.117 s** for
the entire targeted GUT run (`wi-finish-timing.log`). No timing assertion or
gameplay value was weakened. This supersedes earlier pending-run notes below;
the partial local full run is not counted as a pass.

## Parent acquisition/evolution work

Added shared admission and selected-family evolution policy, real resource
generation for ten identity cards, 24 evolutions and six transformation cards.
New content is gated by runtime admission; all twelve were admitted at
`58aa3a03` after the combined side/rail operation checks passed. Legacy draft sampling
excludes new identity/modifier cards before draws. Evolved saves validate actual
card ownership and accepted family selections. Lab installs use the same real
cards/requirements; ineligible slot choices cannot consume/close a draft.

Initial new policy checks: **5/5 tests / 151 assertions**, 0.851 s, fresh
user-data directory (`wi-evolution-policy-first.log`), no script diagnostics.
The first standalone content-generator invocation pulled an autoload-dependent
policy before autoload registration; generator now constructs its deterministic
card id locally and the corrected invocation has no script errors. Baseline
shutdown resource diagnostic remains. All broader checks remain pending.

## Integrated worker handoffs

| Work | Integrated commit | Worker-local evidence |
|---|---|---|
| Transformations / frozen lethal plans | `e2971c7b` | 330/330, 17,715 assertions |
| Executor lifecycle and contextual controls | `052652f4` | 163/163, 7,778 assertions |
| Rail operation authority | `31b89ae6`, `e99e336e` | 79/79, 6,396 assertions |
| All-family layered audio | `0660abc3` | 112/112, 5,393 assertions |
| Modifier producer wiring | `c10e5841`, `b3725daf` | 666/666, 24,442 assertions |
| Side/rail charge and build metadata | `446ff6ad` | 441/441, 18,830 assertions |

Parent combined archetype/rearview operation run: **155/155, 13,450 assertions**,
31 scripts, no script diagnostics (`wi-finish-parity.log`). Admission subsequently
moved eight definitions into the live directory and enabled the ten remaining
identities. The new real-card/runtime/seeded-offer/lab-gate admission check passes
3/3 (`wi-admission-target.log`). Initial broad admission verification exposed the
obsolete two-admitted catalog assertion and exceeded 180 seconds in RunVariety's
seed sweep. The assertion's explicit contract amendment preserves route and
unknown-refusal checks; policy catalog caching avoids repeated resource walks.

The 40 new cards have shipped-art aliases: ten identities, 24 evolutions and six
transformations, bringing the registry to **158**. Parent static-site checks now
validate the twelve named identity rows and 24 non-stackable evolution rows with
prerequisite descriptions. **23/23 site tests and site build pass.** Audio Python
verification passes **20/20**. These are content/tool checks, not listening.
Parent fresh-profile audio/skins/upgrades run also passes **240/240 tests,
11,328 assertions across 61 scripts** (`wi-finish-content.log`), with no script,
parse, compile or load diagnostics. Only baseline shutdown resource diagnostics
remain. Static-site size guard passes (172 files, 23,539,041 bytes).

Rendered lab evidence at `469b4dba`: real title keyboard entry, twelve-identity
dropdown (13 rows including None), scroll/focus through Void Anchors, and locked
Mirror evolution rows are readable at 1280x720. Captures are in
`build/wi-captures/identity-{editor,catalog,catalog-end,evolution-locked}.png`.
The local capture driver is `/tmp/opencode/wi-finish-lab-capture.gd`, running
Compatibility under Xvfb/llvmpipe. This verifies layout/input visibility, not
human playtesting or listening. No script/load diagnostics; fallback-renderer
MSAA/VSync limitations and baseline shutdown diagnostics remain.

## Current acceptance leases

At `869df1c9` four isolated Astra workers own the final live seams, real P3/P4
acquisition/evolution checks, six live demonstrations and uninterrupted campaign
evidence. Exact files and tests are in `finish_contract.md`. No worker edits the
frozen baseline. Parent owns docs/site, subsequent integrated verification,
rendered evidence, comparison metrics, platform CI and PR delivery.

The initial broader regression exposed the unchanged autopilot seed-1 contract
failing at sector 5 (four clears, zero lives). Classic drafts excluded new
content, but RunMeta shops still sampled the six new transformations. Parent's
WI-CLASSIC-SHOP lease will restore the classic shop pool and compare generated
stock/prices/rerolls against the pre-transformation catalog before rerunning the
unchanged seed sweep. This is a discovered regression, not a balance retune.
The differential shop regression reproduced before the fix (236 failed
assertions), then passed **2/2 tests, 391 assertions** after filtering only
classic transformation cards. It compares stock, prices, rerolls and wallet
across 16 seeds/four sectors; live campaign sampling still reaches all six
transformations across 64 seeds. Logs: `wi-shop-{before,after}.log`.
The already-failing broad run was stopped after that diagnosis; its partial
results are not a passing suite. The unchanged autopilot sweep is rerunning
alongside the newly integrated folder checks.

Final live-seam hooks are integrated as `cdcd01e5`/`a7bc33fa`; six real-input
demos as `e476a5df`; P3/P4 acquisition/evolution as `237dd44f`. Worker evidence
is in WI-LIVE-SEAMS (811/811), WI-DEMOS (6/6 and 106/106 integration), and
WI-ACQUISITION-FINAL (final safeguard check **1,079/1,079**, 50,293 assertions;
evidence integrated as `2b7ea4f5`).
Parent integrated checks and frozen-observer comparisons run at `237dd44f`.
The combined weapons/rearview/integration/run/freeplay/audio check passed
**762/762 tests, 44,904 assertions across 158 scripts**, fresh profile,
440.999 s (`wi-finish-combined.log`). No script/parse/compile/load diagnostics;
only the known shutdown resource diagnostics remain. This includes real P3/P4,
the six live-input demos, final lethal/beam/audio seams and the shop regression.
The unchanged autopilot sweep now passes **3/3, 12 assertions**, including
all seeds 0–7 clearing and the repeated-seed determinism check
(`wi-finish-autopilot.log`). This confirms the classic-shop correction fixes
the earlier seed-1 loss without weakening the sim contract or tuning combat.

Linux and Web exports succeeded at `8c45fe89`. Linux's exported headless
autoplay smoke passed with no diagnostics. The Web directory is 84,159,951 bytes
(PCK 51,811,568), below the 100 MiB guard. Browser execution is being checked
separately with a locally installed Chromium because this session has no
connected desktop browser and no system Chrome binary.

Continue's freed-shape correction is integrated as `a5d5f9aa`. The worker
reproduced it through real last-life death and Continue, then passed 381 tests.
Parent's combined follow-up checks pass **5/5, 545 assertions**, including
real shop transformation installation and stale duplicate rejection before
payment. The latter reproduced a lost-scrap bug before the purchase guard.
RunState's upgrade arrays alias the active build, so the purchase test checks
the parked build for isolation rather than treating the alias as global storage.

Six demonstrations were rendered and encoded; hashes, timing, audio numerical
QA and frame observations are in WI-DEMOS. Parent inspected the contact sheet.
It exposes insufficient distinction for compression, prism and side discharge
effects, now leased to WI-IDENTITY-VISUAL. Gameplay metrics stay frozen.
That correction is integrated as `822dcde6`: distinct accepted-contact geometry
and construct silhouettes, with bounded records and accessibility handling.
The worker passed 357/357 affected tests and reproduced the identical six-demo
fingerprint. Parent's focused VFX/demo rerun passed **10/10, 155 assertions**
after integration (`wi-finish-visual.log`), with no script diagnostics. The
before/after comparison is committed at
`docs/integration/weapon_identity/evidence/visual-compare.webp`.

Chromium loaded the Web export at `/play/` without cross-origin isolation and
reported zero fatal console diagnostics. The initial smoke screenshots stopped
at the opening weapon modal; numeric selection focuses Equip but requires a
separate confirmation. The corrected smoke driver uses Digit1 and Enter, and
parent inspected actual flying/firing/score progress in its decoded screenshot:
`docs/integration/weapon_identity/evidence/browser-flight.webp`. The production
smoke script now follows this same path. No browser game-code change was needed.

The seed-40 uninterrupted campaign is integrated as `c5a3ae6a`/`e9c8cc7f`:
two acquired evolutions, five real tunnel returns, all ten bosses killed,
zero Continues, and JSON resume. Its complete-family restore diagnostic remains
with WI-FAMILY-RESTORE; the existing acceptance assertions remain intact while
that worker adds full-family equality. Three unique stock-autoplay comparisons
and the matching seed-7 repeat are committed in `finish_measurements.md` and
its four raw reports. No balance data was retuned from this small batch.

Full-family restore is integrated as `e598348a`. The missing trigger came from
an acquired power-bar missile omitted by cold reconstruction; slot snapshots
now retain those observed inputs and share the live draft/mod cap order.
Worker checks passed 743/743 (31,821 assertions), including the strengthened
seed-40 campaign with 42 assertions and unchanged victory metrics. Both slots
now preserve complete families and exact element/trigger counts. The earlier
full run was stopped after the final runtime change; its partial results are
not reported as a pass. A fresh full run and combined final acceptance check
are running against the final implementation.

The final combined acceptance passed **15/15, 297 assertions**, 162.570 s,
fresh profile (`wi-finish-acceptance.log`), with no script/parse/compile/load
diagnostics. It combines full-family restore, the uninterrupted campaign,
six demonstrations and accepted-effect presentation on the same revision.
The committed final campaign report is `finish_campaign_seed40.json`, SHA-256
`5def8f45b558923e2e38bf5c7c8e2adfff8e743abd2cfb0dfde4be7e7cd711a9`.
The final six-demo report still hashes to
`b5a8a07c5c3eb3a187b1607d8e6941f709011c176d61628a473fa82ee45f2a97`.
No implementation acceptance blocker remains. Full-suite and platform CI
results are recorded on the delivery PR; independent review and human evidence
remain separate from author verification.

The earlier branch was merged separately as PR #576; observed remote main is
`d36069b4`. This continuation is delivered in PR #577 with green implementation
CI and linked evidence. The new implementation remains independent-review
pending. No release was published by this continuation.
