# WI-RUNTIME-AUDIT — hand-off

## Done

Read the required architecture/backlog, all three program documents, all six
named BB reports and `docs/evolution/WEAVE_CONVERGENCE.md`. Audited all 12
behaviour scripts and definitions, their named tests and historical evidence,
then traced actual WeaponBuild/Rack/draft/save, charge, reflection, hit/kill,
Fusion/Weave, audio and campaign rail paths.

The full report is
[`docs/integration/weapon_identity/runtime_audit.md`](../integration/weapon_identity/runtime_audit.md).
It includes exact file leases and named integration checks for the first proof.

## Authoritative findings

- Counts verified at `3fa0b009`: **12 behaviour scripts, four normal defs,
  eight pending defs**. All relevant behaviour/rail commits are already in this
  branch's ancestry; no separate active archetype-runtime branch was found.
- **No behaviour has a production caller.** Every archetype currently lacks
  acquisition, horizontal execution, rail execution and playable evolution.
  FamilyComposer is also test-only.
- Evidence is not uniform: the four normal archetypes have standalone tests,
  side/rear source art and 14 rendered audio layers each. The eight pending
  archetypes have standalone tests only. Runtime visual/listening/human
  acceptance is unobserved for all 12. Existing WeaponDef rail captures and
  Overdrive finales are not archetype integration evidence.
- The existing callback context is reusable, but output APIs differ: Mirror,
  Solar and Graviton drain `outputs()`; Chrono and PendingBehaviour require
  `clear_outputs()`. Pending outputs duplicate accepted budget events and must
  not be applied twice. The report classifies every effect/output and its
  required consumer.
- WeaponBuild lacks identity/evolution/mechanic fields. WeaponRack already owns
  the correct two-slot swap transaction and RunSnapshot already persists its
  builds; those paths should be extended rather than replaced.
- ChargeWiring supplies real direct stage/cancel signals, but no behaviour
  listens. Solar cannot use the stock stage-2 compatibility auto-completion as
  an overload demonstration. CombatKit and CampaignFlight remove real reflected
  shots but do not publish the attributed projectile facts Mirror needs.
- BulletPool lacks stable projectile serials and per-shot behaviour cause;
  RailWeaponPool lacks the equivalent cause. Existing Fusion/Weave reports must
  not be silently triggered by archetype secondary damage.
- RailWeapons already supplies native pools, stable target queries, fixed unit
  conversion, CampaignFlight damage/weakpoint authority, swap/charge lifecycle
  and presentation primitives. It has no archetype executor and should gain a
  small adapter, not a second weapon implementation.

## Recommendation

Dispatch one bounded **ArchetypeExecutor** owned by live WeaponSystem, with one
behaviour runtime per WeaponBuild, a rack-scoped monotonic clock/budget and two
small space adapters. Preserve existing behaviours and their hard-reset
`on_swap()` semantics; parking is a separate direct lifecycle operation. Use
actual reflected-shot and accepted-damage facts, not new invented EventBus
signals. Route effects by kind so spawn reservations, direct damage and
presentation cannot be applied twice.

Choose **Mirror Engine + Solar Lance** for the first normal-campaign proof.
They exercise reflection/charge, pooled projectiles/sustained beam damage,
swap/save/tunnel continuity and distinct rendered audio. The report specifies
normal first-two-draft acquisition, exact controls, non-overlapping
WI-RUNTIME/WI-RAIL/WI-AUDIO file leases and named new tests. WI-COMPOSE retains
the later FamilyComposer migration; WI-CONTENT owns the other eight admissions;
no twelve-script rewrite is recommended.

## Left for implementation owners

1. Pin the executor/direct-adapter API and per-slot/clock snapshot contract.
2. Implement Mirror/Solar acquisition and horizontal execution with real
   reflected-projectile and accepted-hit facts.
3. Bind that same executor through RailWeapons and CampaignFlight, then add the
   bounded semantic audio profile and loop retirement.
4. Run the named new checks plus existing archetype/rack/charge/reflection/
   rearview/audio/snapshot/sim suites; obtain separate normal-run visual,
   listening and human evidence before advancing the scorecard.

## Verification and workspace limits

Source/contract audit only. No Godot engine/import/test process, source/test/
resource edit, checkout/reset/merge, commit, push or subagent was used. Only
these two owned documentation files were written:

- `docs/integration/weapon_identity/runtime_audit.md`
- `docs/progress/WI-RUNTIME-AUDIT.md`

Other workers' untracked baseline/audit files and parent-owned BACKLOG changes
were left untouched. Historical test results are cited as reports, not as tests
run by this worker.
