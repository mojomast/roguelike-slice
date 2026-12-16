# WI-EFFECT-AUTHORITY — shared runtime expansion

Owner: Astra, direct implementation per user. Independent review pending.
Prerequisite: first-proof affected checks passed 1,437/1,437; WI-ACCESS has live
acquisition/lab integration and recorded rendered evidence.

Contract: `docs/integration/weapon_identity/expansion_contract.md` §3–5, §7 P1.
Files owned are the P1 list, plus new
`src/weapons/archetypes/horizontal_archetype_operations.gd` and UID to keep the
side operation adapter bounded, and `src/vfx/archetype_weapon_view.gd` for the
bounded presentation records consumed by those operations. Existing first-proof
tests remain assertions-preserving. New named tests are
`tests/weapons/archetypes/test_archetype_effect_authority.gd` and
`tests/integration/test_archetype_side_operations.gd` (+ UIDs).

Implementation order: declarative dispatch/ownership/bounds; authoritative side
operations/facts; causal integration checks. This does not admit pending content;
P2's equivalent rail capabilities and P3's acquisition admission remain required.
In-flight effects retire in their original space, not whichever adapter is now
active. Charge cancellation is not release. Deferred work has a hard 64 cap.
Selected evolution ids are revalidated after restore; behaviour snapshots cannot
grant an evolution the WeaponBuild does not own.

Check first-proof weapon/archetype, rearview, integration and audio folders after
dispatch changes; broaden to P1-touched folders after side operations. Record
counts and every incomplete operation here before handing off.

Motion authority amendment: also owns `src/components/mover.gd` for a bounded
external-impulse accumulator consumed by its existing fixed-step tick. This
avoids moving bodies behind their movement driver's back or mutating shared
MoveDefs. Stationary/held movers and bosses can reject the operation.

## Initial implementation and verification (superseded below)

Declarative factory/charge/evolution/sound/route policy now replaces the first
pair's executor dispatch branches. Unknown routes refuse explicitly. Deferred
work is capped at 64; submit-time slot/owner stamps survive tick-history pruning;
effect retirement targets the originating adapter. Sunline presentation stays
at launch. Restore validates evolution ownership before applying serialized state.

Side APIs now resolve stable projectile ids for nudge/intercept/capture/hold/
release, apply external impulses through Mover, resolve region hits once per
entity through existing armor/weakpoint/typing damage authority, and clamp
Health healing without life/score rewards. Real near-miss marking supplies unique
positive-gap graze facts. Movement samples reset on perspective/park boundaries.
Direct/region/heal/intercept/accepted-echo event routes exist in the shared
executor; all pending identity acquisition stays disabled.

First dispatch check failed to parse one inferred bool. After the explicit type
fix, the combined operation check passed 309/311 tests, with all twelve new
direct checks passing. The two old restore regressions exposed a destructive
Mirror evolution setter called after restore. Evolution configuration now occurs
before validated restore, preserving captured energy; named assertions remain
unchanged. A deferred pause-focus callback is drained in the new campaign fixture
before teardown. Full-suite result is pending in `wi-astra-full-first.log`.

The full-suite launch exposed an incomplete verification snapshot: the newly
synced baseline test preloads `tools/weapon_identity_baseline_metrics.gd`, which
had not been copied into the cache. Its dependent parse errors make that run
ineligible as full-suite acceptance even if the remaining scripts pass. Sync the
tool/UID handoff and rerun with no ignored scripts. The baseline source/evidence
tree itself remains frozen and is not rewritten by this cache correction.

Still required for P1 completion: request-to-authority routing and outcome
feedback for Graviton constructs/orbits; ordinary main/missile/beam contact
provenance for trigger identities; real graze/live-projectile fact adaptation
in behaviors; generic cancellation for all stage-affine behaviors; construct
presentation lifecycle; real Graviton/Chrono behavior-to-adapter integration.
Current side-operation tests are not proof of those missing paths. P2–P5 remain
queued. All new code remains independent-review pending.

## Request-routing continuation contract

P1 additionally owns `src/weapons/archetypes/archetype_requests.gd` (+ UID),
and the Graviton/Chrono/Orbital/Storm/Singularity behaviour files for operation
feedback, live-fact key adaptation and cancellation only. Request routing uses
the catalog operation names; the executor owns all causes, while behaviours keep
their existing reservation accounting. A refused capture must remove the pending
orbit and return its reservation. Held projectiles retire by owning cause.
Graviton wells/orbits are perspective-local and retire on park; cancellation
alone clears charge without removing an established field. No aggregate collapse
visual may apply damage a second time.

Named checks extend the two P1 test files with real Graviton pull/capture/release,
capture refusal rollback, park/close cleanup, Chrono accepted echo contacts and
charge cancellation. These exercise the production executor with locally supplied
behaviours before public admission, which still requires P2 parity.

The first broad run has also reported two existing seed-7 Dreadnought assertions
failing (`test_level2_autopilot.gd`, `test_level2_boss_defeats.gd`). Those tests
remain untouched. Their diagnostic includes a living Dreadnought at 250.1139 HP
after all three turrets died. Full acceptance is blocked pending isolation of
that regression; P1 request routing can proceed independently.

Ordinary-contact lease amendment: P1 also owns
`src/weapons/{weapon_system_fire,missile_swarm}.gd`,
`src/bullets/pattern_runner.gd` and new
`src/weapons/archetypes/weapon_contact_facts.gd` (+ UID). Carry immutable
launch owner metadata through ordinary projectiles, delayed patterns, missiles,
fragments and ripples; beams/rail/chain report their actual accepted HP loss.
Existing damage amounts, Fusion reporting and swap bonuses keep their current
owners. Only accepted positive damage produces archetype hit/kill callbacks.
The P1 side integration file checks old-slot lethal hits, rejected contacts,
actual chain/beam/missile/ripple callbacks and no replacement-build inheritance.
Those contact checks live in new `tests/integration/test_weapon_contact_facts.gd`
(+ UID) to keep the existing operation fixture focused.

Request-routing focused verification: 54/54 tests, 2,485 assertions in 8.321 s
(`wi-requests-archetypes-second.log`). This includes real Graviton and Chrono
operation tests and the unchanged first-proof replacement tests. The first
new Chrono fixture moved a CPU position without updating collision transforms;
it now advances real BulletField motion. Teardown also guards disposed pools.
The first broad run completed: 2,603 passing, 7 failing, 4 pending out of 2,614;
two replacement failures are now corrected. Remaining reports involve missing
level-1 art in the verification cache, seed-1 full-run autopilot, seed-7
Dreadnought (two tests), and the first-draft weapon expectation. The baseline
helper parse errors also invalidate that broad run as acceptance.

Contact verification passed 850/850 tests, 29,447 assertions across weapons,
bullets, components, integration, rearview, core and VFX in 67.787 s
(`wi-contact-affected-first.log`). The standalone import and test log contain
no script/parse/compile/load diagnostics. Existing shutdown reports remain
two ObjectDB instances / one resource. The six new contact checks passed,
including real Blood Bloom propagation from an ordinary lethal shot.

Presentation/fact continuation owns the Phase/Prismatic/Void behaviour files
for bounded construct descriptors and park/context lifecycle only, plus the
already-owned Orbital behaviour. The existing request dispatcher synchronizes
these records by owning cause; cosmetic geometry never applies damage.
Additional named side checks cover real graze-to-Storm discharge and bounded
construct retirement on park/replacement/close.

## Latest verified state

Final affected run: **852/852 tests, 29,461 assertions, 192 scripts, 52.287 s**.
Log: `/tmp/opencode/wi-authority-affected-final.log`. No script/parse/compile/load
diagnostics; `git diff --check` passes. The separate baseline-helper check now
passes **15/15 tests / 62 assertions** in 0.415 s, confirming that both baseline
tools are present (`wi-baseline-helper-restored.log`). The frozen baseline itself
was not edited. New engine-generated UIDs have been copied into the source tree.

The current verification snapshot is `/home/mojo/.cache/wi-authority-check`.
It was created independently while the earlier broad run owned `ballet-check`;
the source tree remains `/home/mojo/projects/pew-identity`.

New causal paths verified:
- Graviton requests pull real Mover/projectile state; Perihelion captures real
  hostile bullets, rolls back refused captures, holds/releases attributed shots,
  and cleans held ownership on park. Collapse applies per-target damage once;
  its aggregate visual is not damage. Already-released shots keep their original
  owner after swapping. Graviton's USES affinity leaves compatibility charge
  release available, and cancellation clears stored charge without firing.
- Chrono replay uses the active gun's supplied damage and charge stage, spawns
  only accepted budget events, and receives actual echo-kill feedback without
  recursive recording. Its history/perspective lifecycle still needs work.
- Ordinary shots, generated delayed patterns, beams, rail, chain, missiles,
  missile fragments and ripples carry launch ownership into accepted facts.
  The live tests check parked-slot lethal attribution, effective damage,
  invulnerability rejection, replacement identity rejection and real Bloom
  propagation. Passive identities preserve primary-gun firing.
- Orbital reads live projectile rows; Storm reads the real graze queue and uses
  its authoritative edge gap. Three real near misses cause one discharge and
  cannot be recounted from still-live projectiles.
- Bounded construct descriptors feed cause-owned side presentation for Orbital,
  Phase, Prismatic and Void. A live movement test verifies Phase's telegraph and
  retirement/reset across a tunnel transition. These are simple procedural
  records; no new rendered-art or human visual acceptance is claimed.

P1 remains open for parked-timer/restore/perspective reconciliation across all
pending behaviours, contextual prism deploy/anchor collapse fire inputs, and
complete per-behaviour lifecycle checks. P2 rail operation/fact parity, P3 public
admission, P4 real evolution acquisition, broader modifiers/audio and P5 demos
remain outstanding. Only Mirror/Solar are publicly admitted. New code is still
independent-review pending.

Full-suite reconciliation (WI-CONSOLIDATE, 2026-12-16): the art-key failures were
missing Mirror/Solar card aliases, not missing copied assets. Classic draft
sampling, dead-part targeting and timed typing under a live boss were corrected.
A resumed snapshot fixture now restores controlled input rather than reading
saved auto-fire settings, retaining every original assertion and adding
idle/explicit-fire/no-duplicate checks. Full CI on pushed commit `0bfdef8f`
passes **2,643 tests / 144,755 assertions on both Ubuntu and Windows**, with
zero failures and four existing pending tests; the static-site job also passes.
Exact history and evidence: `docs/progress/WI-CONSOLIDATE.md`. The P1–P5 and
independent-review gates above remain open.
