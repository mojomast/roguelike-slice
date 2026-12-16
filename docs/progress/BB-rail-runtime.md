# BB-rail-runtime — native rail weapon adapter

Subcontract of BB-rail-weapons. Owns new `src/rearview/rail_weapons.gd`,
`src/rearview/rail_weapon_*.gd`, `tests/rearview/test_rail_weapons.gd`, this note.
Parent owns integration, authoritative campaign HP/damage, rendering, engine
imports, UID generation and test execution. No engine process is run by this worker.

## Review correction contract

Own runtime corrections for R1 metadata, R3–R9 and R11 in
`docs/progress/BB-rail-weapon-review.md`, within the files above (including a
`rail_weapon_status.gd` helper). Done means shared WeaveLook/effect metadata,
lethal elemental reactions, collider-overlap splash, deferred budget contacts,
valid option shots, authoritative swap bonus/build handoff, orthonormal missile
fragments, shared base status behavior and side weave-chain hop policy.
Parent owns R1 rendering and R10 ACTIVE→EXIT integration. Regression checks in
`test_rail_weapons.gd` cover each finding; parent runs them plus the rearview suite.
No engine processes or commits are performed by this worker.

## Integration API (stable)

```gdscript
var weapons := RailWeapons.new()
weapons.bind(world, mode) # after mode.begin; can precede ACTIVE
weapons.step(intent, GameWorld.DT) # once per ACTIVE tick, after rail movement
weapons.close() # on every return/abort; idempotent
```

The runtime additionally refuses non-fixed dt and non-ACTIVE firing/swapping.
It reads the live receiver, WeaponDefs and effective `world.ctx.rules`. Tab
emits the existing `weapon_swap_requested` event and then re-reads the rack.
The active rack cooldown advances alongside the local weapon clock; side
weapon clocks, projectiles and world time stay suspended. The parent must not
tick the rack a second time. Entry copies the main cooldowns, sustained-fire
ramp and heat gauge; their rail copies advance independently. Explicit swaps
continue through the existing rack/run-controller transaction.

Campaign damage is exclusively `mode.flight.damage_target(mode, id, amount)`
returning true when damage was accepted. Targets are `drone` and `guardian`;
guardian is damageable only with `flight.sprites[id] == "miniboss_weakpoint"`.
Destroyed ids must disappear from `rail_space` synchronously. Environment,
pickups, signs and enemy shots never become weapon damage targets.

### Renderer

`weapons.primitives: Array[Dictionary]` is rebuilt from bounded pooled records
after step. It is read-only, and records must not be retained across ticks.
All positions are **rail Vector3**, sizes/radii/widths are **rail units**.
Project with the same `DepthProjector` as the actors. Never use screen positions
for gameplay. Fields shared by every primitive:

- `kind: StringName`: `bullet`, `missile`, `ripple`, `weave`, `beam`, `rail`,
  `arc`, `burst`, `muzzle`, `option`, `charge`.
- `position`, `previous`, `origin`, `from`, `to`: Vector3.
- `direction`, `side`, `up`: oriented Vector3 basis, `velocity`: Vector3.
- `color: Color`, `asset_key: String`, `vfx_id`, `weapon_id`: StringName.
  Resolve nonempty art keys through SkinLibrary (the protagonist/side art set).
- `size: Vector2` (longitudinal, transverse), `radius`, `width`: float.
- `age`, `life`: seconds; `delay > 0` means a scheduled shot is not visible yet.
- `points: PackedVector3Array` for arcs; `progress: float` for charge.
- `continuous: bool`: held beam, removed on release/swap/close.
- `look: Dictionary`: cached, read-only `WeaveLook.resolve()` snapshot with
  `gun`, `teeth`, `fan` (radians), `length` (logical pixels), `shapes`,
  `motions`, `impacts`, `elements` (bitmask), `head`, `tail`, `spark`, `combo`,
  `recipe`, `valid`, and the LayerStack `signature`. Woven shots use `head`
  as their fallback color. Base shots, beams, missiles, ripples, charge,
  muzzles/impacts and woven children/effects carry this metadata too.
  Existing shots keep their snapshot when the live build changes.
- `effect: Dictionary`: cached VfxDef metadata (`color`, `asset_key`, `life`,
  `blocks`). Each block preserves `block`, `delay`, `params`, `material`,
  `texture`, `skip_if_art`. Block parameters retain **authored logical units**:
  apply the uniform rail conversion once. Flipbooks retain all keys, sizes,
  durations/fade/scale settings; lightning retains jitter/segments/reroll/forks.
- `trail: Dictionary`: missile trail VfxDef metadata in the same schema,
  separate from its `bullet_missile` body key. Line-trail gradient/core colors,
  widths, point limits and blend mode remain authored.
- `impact_vfx: StringName`: source contact VFX, distinct from travel/trail VFX.
  Empty means no authored contact effect. Transient effects retain the full
  VfxDef lifetime, so authored flipbooks are not cut short at 0.45 seconds.

`bullet`/`weave` use position and previous for travel streaks. `missile` adds
weapon trail VFX id. `ripple` is a disc in the side/up plane, centered at position.
`beam`/`rail` use from/to; `arc` uses points. `burst`/`muzzle` use position/radius.
`option` uses the `option` art key. Charge radius/progress grow with held time.
Non-continuous effects fade with `1 - age/life`. Beams stop at the nearest hull;
rails pierce. Colors come from BulletDef, VfxDef blocks/materials, essence and
layer definitions plus PlayerShotTint, not a universal laser palette.

## Coordinate mapping

`RailWeaponSpace.UNITS = 0.025`: 40 logical pixels = one rail unit, uniformly
for speeds, accelerations, range, widths and collision radii. A 920 px/s bullet
travels 23 rail units/s. Forward is muzzle-to-reticle; a pattern's +X maps to
that forward axis and its +Y maps to the perpendicular lateral axis. This
preserves signed fan/rear-shot angles and speed ratios. 3D swept sphere contacts
include the target's motion between weapon ticks. No camera scale affects damage.

## Implemented semantics

- **Live loadout:** main and optional missile come from the existing
  `WeaponSystem`/`PowerBar` selectors every tick. Damage, fire rate, spin-up,
  beam width, missile count, option formation and shot bounces read RuleSet.
- **Projectiles:** unchanged `PatternRunner.fire()` writes to a rail spawn sink.
  This includes generator delays, accents, offsets, wall/fan/ring headings,
  per-shot speeds and phase staggering. `BulletFieldMath` supplies turning,
  acceleration/braking and wave displacement. Hits are swept, not hitscan.
- **Beam/rail/chain:** continuous DPS stops on the nearest hull, including
  invulnerable guardian armor; rail damage pierces all intersected damageable
  targets within authored range; chains use bounded nearest-neighbor hops with
  stable id tie-breaking and no repeat target. Release removes held beams.
- **Missiles:** authored speed, acceleration, turn, lifetime and blast radius;
  shared `MissileSwarm.pattern_for()` selects normal, mirrored two-way,
  photon first-contact penetration and six-fragment spread behavior.
- **Ripples:** traveling, widening discs use authored speed, start radius,
  growth and lifetime, damaging each target once as the disc crosses it.
- **Fusion:** a local `FusionCore` uses the live absorbed/infused banks and
  missile. Shared `FusionPayloads.configure()` provides essence counts,
  potency, recursion and proc gap. All seven EssenceDef payload modes execute
  against native rail targets, including recipe bonuses and recursive reports.
- **Weave:** `WeavePresenter`'s pure builder, `LayerStack`, `WeaveVolley.plan()`
  and `WeaveVolley.arm()` provide the actual build. Native trajectories support
  fan/radial/orbit/helix/mine/return motion; pierce, bounce, homing, split,
  chain, phase and fork; all LayerDef element/trigger modes; pair reactions,
  DOT racks, marking and kill triggers. Lethal contacts still execute their
  elemental chains/reactions; dead victims retain no rack. Woven chains exclude
  only their immediately previous hop, matching LayerSimFx. Exhausted budgets
  defer contacts before recording hit/phase/pierce state.
- **Options:** trail, fixed, orbit, spread and seek positions; authored
  `options_fire`, option spread headings and optional hostile-shot blocking.
  Projectile bounds include the valid formation's widening launch corridor,
  including outer fixed options with the hull/reticle at a movement limit.
- **Swap handoff:** `swap_volleys` forwards to the live WeaponSystem counter;
  rail and side volleys spend the same grant. Unspent grants survive return.
  Rebuilt rail stacks update the live `weapons.weave` summary and announce the
  existing `weave_changed` event, so each repeated swap parks the leaving gun.
- **Base statuses:** `RailWeaponStatus` uses shared StatusEffects and CombatFeel
  tuning. Beam burn refreshes on direct hits and ticks locally after release.
  Arc spreads shock/slow with the shared hop/radius/falloff policy. As in
  CombatFeel, shock adds no secondary damage and slow does not alter motion.
- **Area damage:** fusion blasts, woven explosions and missile splashes use
  collider sphere overlap. Guardian armor still rejects all damage centrally.
  Spread missiles construct an orthonormal plane from the current steered heading.
- **Charge:** local `ChargeWiring` handles staged definitions and dedicated
  default charge. Staged releases use the equipped WeaponDef; default dedicated
  charge uses CombatKit's authored player shot/speed/spread, including on a beam.
  Legacy `charge_time` releases retain the definition's damage/count/spread.
  Heat gating uses a private `HeatGauge`; swap/transition/close cancel
  charge without releasing a phantom shot.
- **Audio:** firing uses explicit `WeaponDef.sound` first, then the first
  authored sound block in muzzle/beam VFX. Impact bursts use their VFX sound
  hook/pitch/jitter. These lookups are cached; all requests go through EventBus
  and AudioDirector's existing voice admission/mix.
- **Bounds:** 256 bullets, 48 missiles, 24 rings, 48 weave shots, 128 transient
  effects, eight options and one charge record: **513 published records max**.
  Pools reject excess spawns. Fusion keeps its 128-report/40-proc limits;
  weave keeps its 24 damage events/tick, depth-three and four-hop limits.
  Removed targets are pruned from local status/proc caches.

## Deliberate adaptations and remaining parity gaps

This is data/composition continuity in native rail space, not a claim of
pixel-identical side simulation:

- Side-plane patterns map to a muzzle/reticle basis. Orbit is around the forward
  axis, rings are cross-sectional discs, and bounce boundaries are the widening
  tunnel walls. These are spatial adaptations; screen pixels never determine hits.
- The adapter publishes VFX/art/color primitives. It does not instantiate the
  complete 2D VfxDef block graph: particles, distortion, hit-stop, aura/muzzle
  accent choreography are not replayed here. Authored firing/impact sound hooks
  are forwarded separately. The parent owns rendered polish.
- Power-held option-formation cycling and the side OptionTrail's formation
  interpolation are not implemented here. Existing formation selection and
  the supported RuleSet formations are read; trail history starts rail-local.
- Base-weapon StatusEffects and weave LayerDef-driven DOT/burst/amplification/
  reactions execute locally. Leech restores aggregate rail health up to the section-entry cap rather than
  modifying the suspended side-player Health component.
- Dash, bomb, parry and lock-on ability orchestration belongs to the parent
  campaign flight, not this weapon adapter. This handoff does not claim full
  ability parity for those controls.
- Already-fired woven shots retain
  their build snapshot through a swap, rather than borrowing the latest stack's
  copy multipliers.

## Validation and handoff

**Runtime implementation ready for parent validation; no `src/weapons/`, core, campaign, mode or presenter
files were changed by this worker.** The parent has integrated bind/close in
CampaignTunnel, post-movement stepping in RearViewMode and primitive rendering
in RailArsenalView.

The new `tests/rearview/test_rail_weapons.gd` owns these contract checks:

- `test_projectiles_travel_and_use_live_damage_rules_without_advancing_side_state`
- `test_live_rate_main_missile_and_option_loadout`
- `test_beam_stops_on_first_hull_and_release_removes_it`
- `test_rail_pierces_in_range_targets_but_not_guardian_armor`
- `test_chain_hops_without_repeating_targets`
- `test_missiles_home_and_splash_and_ripples_hit_each_target_once`
- `test_swept_contacts_catch_crossing_targets_between_weapon_ticks`
- `test_charge_releases_actual_pattern_and_close_cancels_every_primitive`
- `test_fusion_uses_recipe_potency_and_on_hit_payloads`
- `test_current_named_weaves_arm_shared_plans_and_keep_damage_bounded`
- `test_swap_uses_existing_event_only_while_active_and_preserves_side_clock`

Worker validation: all owned GDScript files parsed with gdtoolkit 4.8, and
`git diff --check` was clean. Optional gdtoolkit lint reported formatting/large
argument-list issues, not parser failures; long expressions were subsequently
wrapped. No Godot engine/import process or commit was run by this worker.

**Parent-reported validation before the audio follow-up below:** full
`tests/rearview` passes **38/38 tests,
5,197 assertions**; screenshots of all six weapon families render without
script errors. Independent source review is underway. The parent retains
ownership of final engine checks, UIDs, captures, CI and commit. This earlier
baseline predates the correctness follow-up below.

### Audio follow-up — ready for parent rerun

The rendered-demo sound gap is fixed in the existing owned files:

- `rail_weapon_style.gd`: cached `sound_for()` reads the authored hook, pitch
  and pitch jitter. `firing_sound()` gives explicit WeaponDef sound priority;
  otherwise it selects muzzle then beam, emitting a single firing cue per
  volley regardless of option count. `effect_sound()` forwards impact bursts.
- `rail_weapon_fire.gd`: normal firing and continuous beams use that lookup;
  non-muzzle bursts forward impact audio. Muzzle visuals cannot double the
  explicit/fallback firing cue. Audio remains independent of visual pool capacity.
- `rail_weapons.gd`: close clears local sound timestamps, so rebinding onto a
  new local clock can play immediately.
- `tests/rearview/test_rail_weapons.gd`: EventBus signal spy verifies actual
  laser and rail VfxDef hooks, explicit-sound precedence, release/close silence,
  rebind reset, option coalescing and missile impact pitch/contact timing.

Held beams request sound at most once per **0.12 seconds**, also respecting
`SfxMix.min_gap(hook)`. Other same-hook requests coalesce at the existing mix
minimum gap. AudioDirector remains the sole voice-budget/mixing owner; this
adapter creates no audio players or scheduled callbacks. Release therefore
cannot produce another beam request.

New named checks:
- `test_laser_uses_authored_sound_at_bounded_cadence_and_stops_on_release`
- `test_rail_uses_authored_fire_sound_once_per_volley_and_explicit_sound_takes_priority`
- `test_missile_plays_authored_impact_pitch_only_after_contact`

All four changed GDScript files pass gdtoolkit parsing; `git diff --check`
remains clean. **No engine, import or tests were run for this follow-up.** The
parent is running its snapshot-cache recording/full suite and will rerun the
affected tests after this handoff. Gameplay/damage/movement semantics are unchanged.
The audio-only code/test delta is also available for inspection at
`/tmp/opencode/BB-rail-audio.patch` (changes are already applied in the shared tree).

## Independent-review correctness follow-up

Runtime corrections for **R1 metadata, R3–R9 and R11** are applied. R1 renderer
consumption and R10 ACTIVE→EXIT cancellation remain parent-owned. The renderer
schema above is the handoff for `look`, `effect`, `trail` and `impact_vfx`.
`rail_weapon_status.gd` is new; parent must include its generated UID/import in
the centralized snapshot and delivery.

The damage fixture now supports synchronous lethal removal and an ordered
contact log. Fourteen new regression tests bring the owned file to **28 tests**:

| Finding | Named checks in `tests/rearview/test_rail_weapons.gd` |
|---|---|
| R1 | `test_named_weaves_preserve_resolved_element_colors_and_signatures`; `test_authored_flipbooks_trails_and_source_impacts_reach_primitives` |
| R3 | `test_lethal_weave_hit_still_chains_and_reacts`; `test_lethal_weave_reaction_keeps_its_children_and_look` |
| R4 | `test_blast_damages_struck_large_guardian`; `test_splash_reaches_neighbor_hull_with_center_outside_radius` |
| R5 | `test_exhausted_weave_budget_does_not_consume_contact` |
| R6 | `test_four_fixed_options_keep_forward_shots_alive` |
| R7 | `test_tunnel_swap_bonus_is_spent_once_across_return`; `test_tunnel_round_trip_swaps_park_the_current_build_summary` |
| R8 | `test_steered_spread_missile_fragments_have_equal_speed_and_spacing` |
| R9 | `test_laser_burn_damage_continues_after_release`; `test_arc_status_spread_matches_combat_feel_without_secondary_damage` |
| R11 | `test_weave_chain_matches_side_hops_with_two_surviving_targets` |

The named-weave catalog test now compares shared WeaveLook colors/fields rather
than combo label gold. The base-chain test locates its arc by kind now that
authored contact effects are also present. The arc status differential uses
actual CombatFeel; the weave-chain differential executes actual LayerSimFx
against CombatSpace and compares ordered IDs and damage. Swap checks exercise
the real RunController event transaction and the first side volley after close.

Parent reported **409/409 passing before this correctness follow-up**. Those
results do not validate these new changes. Engine/import execution, all affected
GUT reruns, renderer captures, independent re-review and CI stay centralized
with the parent. No worker engine process or commit was run.

Worker validation for this follow-up: all twelve runtime/helper scripts and the
owned test file parse with gdtoolkit; owned-file trailing-whitespace checks and
`git diff --check` pass. This is syntax validation, not Godot static analysis or
GUT execution. The scoped review-fix delta is
`/tmp/opencode/BB-rail-review-fixes.patch`; it is already applied in the shared
tree. No implementation blocker remains; parent reruns and independent re-review
are pending.
