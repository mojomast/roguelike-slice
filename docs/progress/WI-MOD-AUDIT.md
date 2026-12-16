# WI-MOD-AUDIT progress

Status: **audit complete; implementation contract handed off**. Base inspected:
`3fa0b009616b94841800a673b160b78c43ddbd61`, descendant of merged Bullet Ballet
`136fbc7b`.

## Done

Read the required AGENTS/ARCHITECTURE/BACKLOG, Weapon Identity
PROGRAM/QUEUE/SCORECARD, BB campaign/audio/rail-runtime/rail-weapons/
rail-weapon-review/typing notes, and WEAVE_CONVERGENCE. Inspected actual source
and data for FamilyComposer, all five modifier-family resources and
compatibility, LayerStack, WeaveVolley/Presenter/Sim/SimFx/Shot, FusionCore/
Payloads/Presenter, WeaponBuild/Rack/System, RunSnapshot/RunController, and the
native rail weapon/fusion/layer/motion/pool equivalents. Also inspected all
twelve archetype behaviours and their family restrictions for the interaction
contract.

Wrote `docs/integration/weapon_identity/modifier_audit.md` with:

- source evidence that side `LayerSim.on_shot` and rail
  `RailWeaponLayers.volley` share the exact `WeaveVolley.plan`/`arm` boundary;
- live max/count/OR convergence examples and the composer/catalog blockers to a
  naïve switch;
- one cached immutable plan per build revision, legacy normalization preserving
  per-ID authored counts/counters/reaction values and old LayerStack v1 saves;
- immutable in-flight composition ownership (the side currently consults a
  mutable latest `_stack`, unlike rail's per-shot snapshot);
- preservation of Fusion separation and the authoritative BB 1.65 first-volley
  swap counter/handoff;
- twelve bounded archetype/modifier interaction families, explicit cross-slot
  state ownership, and event/entity/audio/VFX limits;
- a six-test differential/convergence/reward/save proof set;
- a minimal WI-COMPOSE file lease excluding runtime-owner
  WeaponSystem/Build/Rack/save/shared files, plus ordered parent hooks.

## Important handoff

Do **not** connect current `FamilyComposer.compose` directly to live volleys.
Its output lacks live arming fields, aggregate params discard per-element and
per-trigger semantics, dropped/capped picks still affect those aggregates, and
new family data has no execution params. Implement the single WeaveVolley
resolver/normalizer and parent-provided revision/state hooks described in the
audit. Generic trigger/transformation execution waits for the authoritative
runtime effect/input hooks; initial integration can be limited to legacy family
resolution and side/rail plan parity.

## Validation and remaining work

This was a documentation-only, read-only code audit. No engine/import/test was
run, and no source, resource, existing test, shared program file, commit or push
was produced. Only the two leased documents were created.

Next: parent pins the runtime revision/state/effect-input schemas, then leases
WI-COMPOSE exactly as in the audit. Parent runs the named new and existing GUT
checks, real campaign/tunnel integration, full suite and independent review.
No modifier behaviour, audio quality, visual result, campaign integration or
balance outcome is claimed by this audit.
