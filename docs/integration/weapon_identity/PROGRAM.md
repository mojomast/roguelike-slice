# Operation Weapon Identity

Owner-authorized 2026-12-16. This program activates the existing twelve
archetypes, family composition, layered weapon audio and measured challenge.
It continues release preparation without changing the release candidate while
its checks run. Program base: `3fa0b009`, descendant of merged Bullet Ballet
`136fbc7b`. PR #574 owns only the current 2.1.0 release/site delivery.

## Production constraints

Preserve five-region typing/tunnels, route passages, focus, Overdrive, musical
graze, boss practice, gore settings and native rail-space weapon continuity.
Preserve seeded RNG, fixed-step gameplay, profiles, save migration defaults,
all three platforms, selected difficulty/accessibility, and final-boss victory
only on an actual kill. Existing modules and progress notes are evidence to
reconcile, not proof of live integration.

## Runtime design direction

- WeaponBuild owns identity, evolution, compatible selections and serializable
  per-slot mechanic state; WeaponRack remains the single swap transaction.
- One deterministic behaviour/effect contract serves horizontal and rail
  contexts. Small space adapters implement target/projectile queries, accepted
  damage, impulses and bounded presentation. Do not clone twelve mechanics.
- Existing effect budgets, rail pools, collision/damage authorities and VFX/art
  resolution are reused. Gameplay facts carry attribution and trigger depth;
  cosmetics consume facts and cannot feed back into gameplay RNG.
- FamilyComposer resolves a build once per revision, with explicit family-slot
  choices/tradeoffs. Both perspectives consume that same result. Preserve
  older snapshots with documented defaults, without silently duplicating weave
  or fusion damage.
- Charge, perfect reflection, graze and swap are explicit mechanic inputs.
  Shared cross-slot state has one lifetime/owner; stored ammo, cooldowns and
  effects must not be copied on every swap or camera transition.
- Audio resolves a bounded profile per build revision. AudioDirector remains
  the sole voice/mix owner; loop retirement and important warning precedence
  are part of the contract.
- Record the unchanged post-Ballet baseline before enabling balance-changing
  paths. Encounter pacing follows measured paired experiments, never hidden
  health matching to player DPS.

The runtime audit must refine these boundaries against actual callback/output
schemas before implementation tickets lease shared files.

## Playable milestones

Player feedback (2026-12-16): the large weapon catalog is not reflected in
ordinary power-bar choices; the player mostly encounters Double and Laser.
Current alternate weapons are primarily card-driven replacements of those
slots, whose labels already resolve to the equipped weapon. Acquisition work
must provide a meaningful opening-sector weapon choice and communicate which
slot/card unlocks each weapon. The two-proof end-of-sector draft path is an
integration milestone, not acceptance of the opening-minute identity goal.

The owner additionally requests regular weapon acquisition and a freely
configurable freeplay mode. `acquisition_contract.md` and `freeplay_contract.md`
define the opening choice, recurring offers and two-build Weapon Lab. Both use
the live catalog and production mechanics; the lab isolates campaign persistence.

1. **Baseline and first proof run:** reliable production-run measurement; two
   truly different archetypes acquired/equipped, swapped and carried through
   existing tunnel transitions with charge/reflection and distinct audio.
2. **Twelve live identities:** all acquisition/effect/evolution paths (two each),
   training laboratory, meaningful early seeded opportunities and HUD feedback.
3. **Build transformation:** family composition, bounded named synergies and
   deliberate cross-slot interactions; sight/sound/control differences measured.
4. **Measured challenge:** policies and paired seed sweeps, director and enemy
   integration, five-boss outcomes, optional risk/reward and difficulty audit.
5. **Acceptance:** six reproducible identity demonstrations and an uninterrupted
   integrated campaign; stress/restarts/Web evidence and separate human/listening
   verification status. Do not substitute a unit suite for these demonstrations.

## Acceptance evidence

The scorecard distinguishes definition, behaviour, acquisition, horizontal,
rail, evolution, modifiers, audio production/runtime/listening, visual,
balance and human verification. Every claimed pass links an exact revision,
named check or artifact. Measurements report seeds, sample size, uncertainty,
boss killed/escaped/death/timeout/invalid separately and effective damage vs
overkill. Large sweeps stay outside merge-critical CI.

Required demonstrations: Mirror (reflection/charge/Overdrive), Singularity
(gravity/electric collapse), Engineer (constructs/prisms), Ghost (movement/
echoes), Infection (biological cascades), Risk Taker (graze/discharge). The
uninterrupted run must include normal start, two archetypes, reflection, staged
charge, draft, physical route, tunnel+return, evolution and a real boss.

## Pipeline

File leases are in QUEUE.md. Four high-reasoning-equivalent workers maximum,
two art workers maximum; bounded implementation workers follow the existing
shared cap. Independent review precedes integration; failed attempts and
escalations remain recorded. No new addon or global architectural rewrite.
Parent owns shared-file integration, imports, final checks, PRs and release
operations. Human/listening evidence is explicitly unknown until observed.
