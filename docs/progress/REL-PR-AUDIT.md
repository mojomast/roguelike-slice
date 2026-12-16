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
