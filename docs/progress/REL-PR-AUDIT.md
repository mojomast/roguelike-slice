# REL-PR-AUDIT — independent integration review

Reviewed 2026-12-16 for REL-INTEGRATION. The user's current authorization covers
all four open PRs (#573, #556, #557, #558); earlier holds are superseded.

## Conclusion

**The complete original #556 evidence and #557/#558 implementation/test content
have already landed on main. Preserve the current main/release versions when
resolving these PRs.** The outstanding PR heads add merge ancestry, not a newer
Mirror Engine or Solar Lance implementation. No behaviour logic or test
differences require reconciliation at the audited hashes.

Both weapon progress notes are already preserved verbatim. All three wave-2
status rows are already preserved verbatim within the newer status document.
Taking a PR's entire `docs/evolution/STATUS.md` would regress later progress.

## Contract and scope

- Owned output: this file only. Parent owns conflict resolution and actual merges.
- Read `AGENTS.md`, `ARCHITECTURE.md`, `BACKLOG.md`,
  `docs/progress/REL-INTEGRATION.md`, evolution tickets/status, and the two weapon
  progress notes, implementations and original tests.
- Done for this audit: compare pinned trees/blobs and original commit ancestry;
  identify evidence to retain; give file-specific resolutions and review concerns.
- Verification performed: read-only Git object/diff/history inspection, GitHub
  PR/branch/compare API reads, and static examination of the original tests.
- No checkout, merge, engine execution, code/test edit, commit or push was
  performed. Runtime/CI checks remain with REL-INTEGRATION.

## Audited revisions

Live GitHub head queries matched these local remote-tracking refs. Main's live
branch API also matched the recorded `origin/main` hash.

| Ref / PR | Commit |
|---|---|
| `release/v2.1.0` / #573 `gameplay/bullet-ballet` | `11715172dc8abe0320355e38a796cc1a054967e5` |
| `origin/main` | `27145b85a731f0771f03bc87f1140fd28ae7abbf` |
| #556 `origin/evo-status-wave-2-reflection-verification-evidence-r3` | `8766f0fd3e768c7bb1aa9b46289471cc87d2a61a` |
| #557 `origin/evo-wpn-mirror-mirror-engine-archetype-behaviour-r3` | `0ab2d08adbf4de366ed068f87db6dff6b0062fac` |
| #558 `origin/evo-wpn-solar-solar-lance-archetype-behaviour-r3` | `c0a5246930dce31bc4bacf133d257e816f125b29` |

At query time #556–558 were OPEN, non-draft, CONFLICTING/DIRTY. #573 was OPEN,
non-draft, MERGEABLE/UNSTABLE. This audit does not certify #573's broader gameplay
changes or interpret UNSTABLE as passing CI.

### History evidence and shallow-clone concern

Original commits are `774e2215` (wave-2 status), `4d4cbe53` (Mirror), and
`6a69a6cf` (Solar). Each is an ancestor of both pinned main and release locally.
GitHub independently confirms original-commit-to-main comparisons as `ahead`,
with `behind_by: 0`, and the original commit as the merge base. This is original
commit integration, not merely a similar replacement implementation.

The repository is **shallow**. Local `merge-base --all` for main versus the three
PR heads reports only the corresponding original commits above. GitHub's live
compare responses select `0aaabae9a3e2706a15075500e22a647ee6c43205` as merge
base and report the original status/weapon changes in their file lists. A local
three-dot diff instead shows only the old 85-to-87 enemy-count updates in
`README.md` and `tools/site/test_extract_data.py`. Those two files are already
byte-identical across main, release and all three PR heads.

Therefore a tiny local three-dot diff is not evidence that GitHub's conflicts
are spurious. Parent should use sufficient history when doing fresh branch-head
merges and verify the resulting tree against the pinned content below. No
history fetch was performed by this reviewer. Avoid broad tree replacement from
these old heads: their missing later files are not intended deletions.

## Exact content comparison

For each row below, the listed blob is identical on pinned main, release, and
the corresponding PR head. #558 also carries the identical Mirror files.

Paths abbreviated below expand to:

- Source: `src/weapons/archetypes/behaviours/<name>_behaviour.gd`
- Test: `tests/weapons/archetypes/behaviours/test_<name>_behaviour.gd`
- Progress: `docs/progress/EVO-WPN-<NAME>.md`

| File | Identical Git blob |
|---|---|
| Mirror source | `1ec52fdd930afce60c5240936c9170e55ca432e4` |
| Mirror source `.uid` | `d698d13de4098cccedf1a078705cb81465536d33` |
| Mirror test | `c82e72507df3b7afb4e5852007896a28c7c0dd68` |
| Mirror test `.uid` | `a77d153eaece13c89c09ea6fc1ce05b579e7f3e2` |
| MIRROR progress | `eade2c91dddc29079dfdf543785a20ae0675903f` |
| Solar source | `fc1b54999d2e1cb4b2d5029a290f3d96d46ae377` |
| Solar source `.uid` | `be68e1a8f0c1014cf3be360678cecdf484ada22b` |
| Solar test | `5088bf07d82c16a91d89c65ead9996a095aac249` |
| Solar test `.uid` | `4f8f868c977945aa8e4d60757bb43b24d4ec0aa6` |
| SOLAR progress | `477c494c39812827e0db07aabd5c27c7f1f1ff54` |

The two `data/archetypes/{mirror_engine,solar_lance}.tres` definitions,
`src/weapons/charge/charge_stage_def.gd`,
`src/weapons/archetypes/archetype_behaviour.gd`, and
`src/weapons/archetypes/effect_budget.gd` are also byte-identical across the
weapon PR heads, main and release. There is no changed charge/evolution/budget
dependency in that comparison that would explain a different interpretation of
the original tests.

Status differs:

- Main/release: `e15982851d777b2b25e1f4d837e7240d715b96b0`.
- All three PR heads: `1455156aa0c0f3ad4d03d2f6329aa43c715a01e9`.

## Documentation evidence to preserve

The three rows introduced by original #556 commit `774e2215` remain unchanged
in the current status document:

1. EVO-REFL-3: headless integration verification, `test_reflect_chain.gd` 2/2,
   `test_perfect_reflect_feedback.gd` 2/2, real enemy round/CombatKit.
2. EVO-INP-1: unit verification, input profiles 2/2 and input rebind 2/2.
3. EVO-TYP-1: unit verification, typing combat rules 3/3 and typing docs 3/3.

All retain the historical wave-1+1b+2 full-suite result: 2301/2305 passing,
4 pending, 0 failures, with their original integration limitations.

The current document additionally preserves later weapon verification (all four
proof archetypes 4/4), modifier-family work, charge wiring, runtime audio assets,
voice-budget wiring, audition harness, resolved-difficulty wiring, encounter
director, route runtime, later art verification, rear-view scaffold, and typing
combat wiring. Retain all of those rows and evidence.

The complete existing weapon progress notes include the historical targeted
results (Mirror: 4/4, 494 assertions; Solar: 4/4, 845 assertions), full-suite
results, assumptions, and outstanding WIRE responsibilities. **There is no
missing PR-only evidence to append.** Their old “uncommitted” wording records
the authors' original handoff; it is not the current Git status.

## Recommended merge resolution

Use the current integration/main tree as the baseline and preserve subsequent
parent work. At the pinned revisions the following resolutions are exact:

| PR | Conflicted content | Resolution |
|---|---|---|
| #556 | `docs/evolution/STATUS.md` | Keep the complete main/release blob `e1598285…`; all three incoming evidence rows already exist. |
| #557 | Same status document | Same resolution; retain later progress. |
| #557 | Mirror source, test, both `.uid` files, `docs/progress/EVO-WPN-MIRROR.md` | Keep current copies; all five incoming files are byte-identical. |
| #558 | Same status document | Same resolution; retain later progress. |
| #558 | Mirror files inherited by this stacked branch | Keep current copies; identical to #557/main. |
| #558 | Solar source, test, both `.uid` files, `docs/progress/EVO-WPN-SOLAR.md` | Keep current copies; all five incoming files are byte-identical. |

When updating an old PR branch by merging current main into it, this means the
**main side** for status, not an unqualified `--ours`. When merging an old PR
into the current integration branch, it means the **integration side**. Resolve
by content/reference, since side labels reverse with merge direction.

For #556–558 a successful resolution should produce **zero net tracked content
change relative to the current integration baseline**, aside from any separately
owned release bookkeeping. Actual merge commits can still establish the open
heads' ancestry. Recheck this expectation if any branch moves after these hashes.
Apply #573 through the parent's own reviewed integration; this audit's zero-diff
expectation does not apply to #573.

## Original tests versus implementation

Static review found no merge-dependent disagreement: the original tests and
implementations are the very same files on main and release.

- Mirror's four tests cover deterministic capture/filtering and attributed
  volleys, both authored evolutions, a 1,075-projectile bounded flood, and JSON
  continuation/swap cleanup. The implementation retains charge scaling,
  reflect-energy scaling, family-based echoes, full-store Silver Eventide lance,
  budget admission before store consumption, and draining outputs.
- Solar's four tests cover deterministic overload geometry/damage and locked aim,
  capped non-overload tracking, both authored evolutions, bounded flood handling,
  and JSON continuation/swap cleanup. The implementation retains 1.8x overload
  geometry, 4.2x damage, generation-1 25% sunline repeats, and one attributed
  Corona widening. The persistence test explicitly mirrors external secondary
  reservations before comparing continuations.

Both suites use these exact test function names:

- `test_base_mechanic_runs_headless_and_is_deterministic`
- `test_both_evolutions_change_the_outputs`
- `test_bounds_hold_under_a_flood_of_events`
- `test_snapshot_round_trips_and_swap_is_clean`

### Review concerns for the parent

1. **Historical results are not fresh release validation.** Neither suite was
   executed during this audit. Run the named tests and weapon-folder checks from
   REL-INTEGRATION after resolving, and inspect parse/ignored-suite output.
2. **These remain standalone behaviours.** Their progress notes explicitly leave
   runtime selection, context feeding, event application and presentation to
   EVO-WIRE-ARCH. Source references to the two behaviour class names at
   `11715172` are their declarations; the direct callers found are the tests.
   Merging these PRs does not prove live weapon integration or graphical review.
3. **Preserve the documented caller contracts.** Mirror's `on_reflect` ignores
   the event payload and boosts energy whenever invoked (source lines 130–138);
   its tests supply a bare `EffectEvent`. A future caller must enforce the
   intended perfect-reflection gate. Capture removal and secondary lifetimes are
   likewise external. Solar's snapshot test requires matching external budget
   reservations (test lines 259–262); a behaviour-only snapshot is not full-world
   restoration. These are existing wiring obligations, not PR/main differences.
4. **The status document itself has older summary wording.** Its header still
   describes wave 1, and the Defects paragraph says difficulty is unwired even
   though the newer EVO-WIRE-DIFF row records wiring. Preserve detailed evidence
   during conflict resolution; any release-summary refresh should use current
   evidence rather than copying the older PR document wholesale.

## Handoff

Completed: content/ancestry comparison, original-test static check, evidence
inventory, and exact resolution recommendation. No content discrepancy blocks
the proposed main-preserving resolutions.

Remaining: parent performs fresh-head merges, records actual merge hashes,
executes the required contract/CI/export checks, and handles #573 and release/site
integration. The dedicated glob/grep tools failed during setup, so read-only
Git/Python searches were used. No engine/test result is claimed by this audit.

## Follow-up — 2.1.0 release metadata review (2026-12-16)

Reviewed prepared release commit
`62be66a6dfd6001dce23a845aff7ed87d9ac0e78`, its metadata changes since
`11715172`, the relevant shipped source, existing BB progress notes, release
workflows, and the parent's supplied targeted-test log. This follow-up owns an
append to this report only. The active REL-SITE implementation is outside this
review; no site code, rendering or deployment approval is given here.

### Integration follow-up

The earlier open-PR/conflict observations above are historical. The parent's
reported merges are present locally: #556 `86f76a64`, #557 `187645b6`, and
#558 `817a0e12`. Independent tree inspection confirms all three have exactly the
same tree as pre-integration main `27145b85`:
`575ff194167346123b42161466b1b71527769e5c`. The stale-head resolutions therefore
preserved current content as recommended. This closes that portion of the
earlier handoff.

### Verdict and required factual corrections

**The new version and gameplay release notes are consistent with the prepared
release branch.** `project.godot:11`, the release-note heading, and the new
prepared-release section all say `2.1.0`. The project diff changes only
`config/version`; the application identity/save-directory configuration is
unchanged. No conflicting hard-coded application version was found in the
release workflows or export presets.

Two existing instructions in `docs/RELEASING.md` should be corrected as part of
the metadata handoff:

1. **Line 65 still gives the executable command `git tag v2.0.0 && git push
   origin v2.0.0` directly below the release instructions.** It now conflicts
   with the stated current version `2.1.0`. Replace the example and its comment
   with `v2.1.0`, or an explicit version placeholder. Keep it clearly identified
   as the later publication step; the prepared metadata does not authorize
   running it.
2. **Line 62 says nothing is built for a release unless a `v*` tag is pushed.**
   The workflow table immediately above and the actual workflows also support
   PR and manual builds. Suggested factual wording: “PR and manual runs build
   verification artifacts. Pushing a `v*` tag publishes/attaches the release
   archives; creating the final tag is a separate publication step.” The new
   prepared-release section correctly distinguishes preparation from tagging.

No required gameplay-claim correction was found. For extra precision,
`docs/releases/v2.1.0.md:25` can call the practice setting **bullet speed**,
matching the actual menu, rather than the broader “speed.” This is a wording
refinement, not a missing feature.

### Claims checked against implementation

| Release claim | Evidence checked |
|---|---|
| Left Alt focus, H Overdrive, Shift/X/K power, Tab swap | `src/core/input_setup.gd:12–20,62–67`; Left Alt is explicitly left-sided. `PlayerController.speed()` applies focused movement and its precision view exposes the hitbox. Both input profiles derive from the same binding table. |
| Four-second forward Overdrive and essence-specific finale | `src/combat/pew_overdrive.gd`: 240 fixed ticks; forward-radius filtering; REFLECTABLE returns and ABSORBABLE removal; unreflectable/rear threats remain; essence selects bounded finale geometry. The wording does not promise blanket invulnerability. |
| All five normal campaign regions have typing/tunnels and retain health/score | All five stage resources name themed combat segments; `data/rearview/campaign.json` covers levels 1–5. `GameWorld.begin_sector()` opts campaign runs into the inserts; `CampaignTunnel.step():82–119` defers for typing/modal/Overdrive; `GameWorld.return_from_tunnel():1023–1041` applies score and aggregate health. `BB-campaign.md` records successful five-region normal-start runs. |
| Main gun, missiles, options, modifiers, fusion and weave in tunnels | `RailWeapons.bind()`, `_sync_loadout()`, `_fire_intent()` and its pools consume the live receiver/rules/rack and shared composition. `BB-rail-weapons.md:51–95` records independent review, affected-suite evidence and visual-identity continuity, with the same omitted full particle/distortion graph and formation cycling disclosed in the release notes. |
| Leading sight, lagging hull, elevated chase view and hollow gates | The existing campaign/rail presentation notes and architecture describe this implementation and its geometry/collision checks. This follow-up does not substitute for the parent's rendered/exported-build checks. |
| Restored Crimson Vein gore presentation | The prepared branch contains the flesh/decal/gib shader fixes and gore-system changes described by `BB-blood.md`; `BB-campaign.md` supersedes the earlier pending local-test handoff. The release note makes no new performance or universal-renderer verification claim. |
| Stage Select B opens encountered-boss practice | `src/ui/stage_select_screen.gd:184–185`; `PracticeMenu` presents encountered boss, phase, bullet-speed and unlimited/three-life controls; `BossPractice.roster()` filters the profile encounter log; `RunController.start_practice()` establishes the isolated training session. |
| Desktop Forward+ fallback; browser Compatibility; save location retained | `project.godot:45–47`, the existing renderer/export contract, and unchanged `user://profile.cfg` / `user://settings.cfg` paths support these claims. This is not a new save-migration or cross-platform save-transfer guarantee. |
| Mirror/Solar source included without promising their full live orchestration | Accurate and consistent with the original audit and progress notes. Overdrive's named essence finales are bounded volley patterns; they do not establish runtime use of the standalone archetype behaviours. |

### Fresh evidence read, not rerun

Inspected `/tmp/opencode/release-integration-targeted.log` directly: **64
scripts, 287 tests, 287 passing, 17,155 assertions**, reported duration 31.634 s.
The original Mirror/Solar suite paths and the 28-test rail-weapon suite are
present. No script parse, failed-load, ignored-suite or collection-error markers
were found. The log ends with the existing diagnostics for **2 leaked ObjectDB
instances and 1 resource still in use**; it should not be described as entirely
error-free. REL-INTEGRATION's narrower “no script parse errors or ignored suites”
statement is supported.

This targeted evidence does not establish the outstanding full Ubuntu/Windows
CI, final three-platform exports, graphical checks or deployment provenance.
The parent retains those checks. This reviewer ran no engine or tests.

### Publication/provenance handoff

- Read the new release notes as **prepared 2.1.0 content**, not proof that those
  features are already in the deployed browser/download build. The website's
  same-build claim at `docs/releases/v2.1.0.md:29–32` remains conditional on the
  planned final same-commit export/deploy. If shared before that evidence exists,
  label the document as prepared/unreleased. Site validation awaits its handoff.
- The existing Pages workflow assembles web and desktop artifacts from the
  workflow revision and supplies `github.sha` to the download manifest. That
  supports the new same-commit preparation instruction; no final artifact or
  live manifest was inspected here.
- The tag workflows currently generate GitHub notes or attach assets; neither
  reads `docs/releases/v2.1.0.md` as a release body. When publication is separately
  authorized, explicitly use the prepared notes if they are intended to be the
  public release text. No workflow/source change is requested by this report.

Follow-up complete: version/claims checked, fresh log examined, and the two
release-instruction corrections recorded for the parent. Only this audit file
was appended; no other document, source, version, branch, commit or remote was
changed by this reviewer.
