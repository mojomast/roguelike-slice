# The Fusion Core

*Shotty Pew Pew 2's weapon-mixing system.* Every gun you power past melts into
the gun you're holding, so every combination does something, and the right
combinations ignite named fusions, some of them deliberately broken.

## How it plays

1. **Absorb.** Whenever your active gun changes (you buy DOUBLE, then LASER, or a
   draft card rewires a slot), the gun you were holding is **absorbed** into the
   Fusion Core instead of being thrown away. The core holds `fusion_slots` guns
   (2 by default); the oldest drops out first.
2. **Missiles always fuse.** An owned missile weapon counts as fused, so buying
   MISSILE in sector 1 already gives you **BOOMSTICK** (Shot + Blast).
3. **Payloads.** Every gun has an **essence**. Each hit your active gun lands
   triggers the payload of every *other* fused essence:

   | Essence | Guns | On hit |
   |---|---|---|
   | Kinetic `KN` | Shot, Rear Guard | A tracer ricochets into the nearest other enemy |
   | Split `SP` | Double, Scatter, Side Winder | A fan of piercing shards sprays forward |
   | Beam `BM` | Laser | A lance of light keeps going through the target |
   | Pierce `PR` | Rail | Every third proc crits the struck enemy |
   | Arc `AR` | Arc | Lightning hops to two nearby enemies |
   | Blast `BL` | All missiles, Mine Layer | An explosion splashes the target and its neighbours |
   | Wave `WV` | Ripple, Wave Shot, Helix | A shockwave ring rolls forward |

   A payload never re-applies the essence of the gun that caused the hit, so a
   missile's explosion doesn't explode again, and your active gun only
   **resonates** with its own essence if you fused a second copy. Extra copies
   of an essence add shards, hops, rings and damage.
4. **Recipes.** When the essences in the core contain a recipe's ingredients,
   the recipe **ignites**: a banner slams onto the screen, the ship gets an aura,
   and the recipe bends the payload rules (more potency, faster procs, bonus
   essences, faster fire, or **recursion**, where payload hits trigger payloads
   again). The most specific recipe wins; among equals, one that uses the gun
   you're holding wins.
5. **Death.** Losing a life empties the core along with the power bar, unless
   `keep_power_on_death` is set.

## Essence Orbs and elites

Elites make a run's fusion path less predictable. As rank rises, the
StageDirector flags some spawns as **elites** (`ELITE_BASE_CHANCE` x rank,
capped at `ELITE_CHANCE_CAP`; none at rank 0). An elite has 1.8x HP, is worth
2.5x points, is tinted gold, wears a gold shimmer (`elite_aura`) and flashes a
telegraph where it enters (`elite_telegraph`). `EventBus.elite_spawned` fires
when it spawns.

**Every elite drops an Essence Orb** when it dies (`essence_drop`). The orb
carries an essence the core doesn't have yet, picked from the sector RNG's
`"essence"` child, so it is deterministic per seed; when the core already
holds every essence, it can be any of them. Orbs drift slower than capsules,
ease toward the middle of the screen, and pull toward the ship from
`ORB_MAGNET` px even without a tractor beam.

Touching an orb **infuses** its essence straight into the core. It doesn't
advance the power bar and doesn't count as a capsule. Infused essences sit
after the absorbed guns and before the missile, ignite recipes like any other
essence (an Arc orb on a Rail + Missile core ignites OMEGA SHOTTY without
ever owning an Arc gun), and the core holds `FusionCore.MAX_INFUSED`
(2) of them, oldest out first. Death empties them along with the core, unless
`keep_power_on_death` holds. Collection plays `essence_collect` at the ship,
tinted with the essence colour, and fires `EventBus.essence_infused`. The HUD
shows infused essences as diamond-framed chips and a "+ ARC ESSENCE INFUSED"
toast.

The HUD also adds a gold **NEW FUSION DISCOVERED** line to the ignition banner
when `EventBus.fusion_discovered` fires, which happens the first time a
profile ever ignites a recipe.

## The recipe book

| Recipe | Needs | What it does |
|---|---|---|
| SHOTTY PEW PEW | Kinetic + Split | +35% fire rate. The title drop. |
| BOOMSTICK | Kinetic + Blast | Payloads x1.4, +10% fire rate |
| THUNDERCLAP | Blast + Arc | Bonus Arc, recursion 1: explosions arc, arcs explode |
| PRISM CANNON | Beam + Split | Two bonus Splits: a rainbow of shards |
| GAUSS STORM | Pierce + Arc | Bonus Arc, procs twice as often |
| HARMONIC LANCE | Wave + Beam | Bonus Beam, faster procs |
| DEATH BLOSSOM | Split + Blast | Bonus Split, recursion 1 |
| TIDAL SHOCK | Wave + Arc | Bonus Wave, payloads x1.2 |
| RICOCHET REACTOR | Kinetic + Kinetic | Bonus Kinetic, payloads x1.3, +15% fire rate |
| MAELSTROM | Wave + Wave | Bonus Wave, payloads x1.3, +5% fire rate |
| RAILSTORM | Pierce + Split | Two bonus Splits, payloads x1.25 |
| SOLAR FLARE | Beam + Blast | Bonus Blast, faster procs |
| OVERCURRENT | Arc + Arc | Bonus Arc, recursion 1 |
| **SUPERNOVA** ⚠ | Blast + Blast | Recursion 2. Two missiles' worth of chain reaction. |
| **RAIL OF GOD** ⚠ | Pierce + Pierce | Payloads x2 |
| **PEW PEW PROTOCOL** ⚠ | Kinetic + Split + Beam + Blast | The classic Shot → Double → Laser → Missile path, weaponised: recursion 1, +25% fire rate |
| **SINGULARITY** ⚠ | Wave + Beam + Blast | Payloads x2, recursion 1, bonus Wave |
| **OMEGA SHOTTY** ⚠ | Pierce + Blast + Arc | Payloads x1.5, recursion 2, procs twice as often. Balance was never an option. |

⚠ = **overload** recipes: a louder ignition with hit-stop, an "OVERLOAD // BROKEN
COMBO" stripe, and an aura that throws sparks.

## Draft cards

| Card | Rarity | Effect |
|---|---|---|
| Fusion Reactor | Uncommon, stackable | `fusion_slots +1` |
| Essence Amp | Common, stackable | `fusion_potency x1.5` |
| Unstable Core | Rare | `fusion_recursion +1`, `fusion_potency x1.2`: chain reactions for every recipe |

## Under the hood

| Piece | File | Role |
|---|---|---|
| `EssenceDef` | `src/weapons/fusion/essence_def.gd`, `data/fusion/essences/*.tres` | Payload kind and numbers, colour, glyph, VFX ids |
| `FusionRecipeDef` | `src/weapons/fusion/fusion_recipe_def.gd`, `data/fusion/recipes/*.tres` | Ingredients (a multiset) and the knobs it turns |
| `FusionLibrary` | `src/weapons/fusion/fusion_library.gd` | Loads both, resolves the active recipe |
| `FusionCore` | `src/weapons/fusion/fusion_core.gd` | Pure state: absorbed guns, essences, active recipe |
| `FusionPayloads` | `src/weapons/fusion/fusion_payloads.gd` | Queues hit reports and runs payloads in `flush()` |
| `FusionPresenter` | `src/weapons/fusion/fusion_presenter.gd` | Keeps payloads in step with the core; absorb/ignite/aura VFX; EventBus announcements |
| `FusionHud` | `src/ui/fusion_hud.gd` | Core panel, absorb and infuse toasts, ignition banner, discovery line |
| `EssenceOrb` | `src/pickups/essence_orb.gd` | The procedurally drawn orb; `PickupField` moves it, `GameWorld` drops it and routes it to `WeaponSystem.infuse` |

**Flow per tick.** `WeaponSystem.update` → `FusionPresenter.update` (observe the
loadout, reconfigure payloads if the core or rules changed) → guns fire and
**report** hits → missiles report hits → `FusionPayloads.flush`. Projectile hits
are resolved by `GameWorld._resolve_player_shots`, which reports them through
`WeaponSystem.on_projectile_hit`; they are flushed on the next tick.

**Determinism.** Everything runs inside the fixed step. Targets come from the
sorted CombatSpace queries (`targets_near`, `overlap_segment`,
`overlap_circle`), the crit cadence is a counter, and there's no RNG. VFX are
cosmetic. The overload ignition's hit-stop goes through the existing
deterministic `hitstop_event` block.

**Bounds.** A depth-0 hit procs on the same enemy at most once every
`PROC_GAP_TICKS` (10) ticks, scaled by the recipe's `proc_gap_mult`. Each flush
runs at most `MAX_PROCS_PER_FLUSH` (40) payloads, recursion included, so even
OMEGA SHOTTY with Unstable Core stays bounded. A continuous beam reports one hit
per impact spark, worth `BEAM_PROC_SCALE` (10%) of its per-second damage.

## Adding content (data only)

- **A recipe.** Add `data/fusion/recipes/<id>.tres` (`FusionRecipeDef`): `requires`
  (repeat an id to need two copies), `display_name`, `tagline`, `color`, and the
  knobs. Set `overload = true` and point `aura_vfx`/`ignite_vfx` at the
  `_overload` effects for a broken one.
- **A new gun.** Set `essence` on its `WeaponDef`; it fuses automatically.
- **A new payload kind** needs a `EssenceDef.Payload` value and a branch in
  `FusionPayloads._run`.
- Tests: `tests/weapons/test_essence_orbs.gd` and
  `tests/stage/test_elite_spawning.gd` cover infusion, orbs and elites.
  `tests/weapons/test_fusion.gd` checks that every weapon names a real
  essence, every payload kind is used, and every recipe's essences and VFX exist.

## Weave

Essences stay the Fusion Core's on-hit payloads. On top of that, each gun
also contributes orthogonal **layers** (a fire pattern, projectile behaviors,
elements and triggers). Absorbing a gun or infusing an essence merges those
layers, with caps, and a matching set of layers can light a named weave
combo. The mix still works when no combo matches. See [WEAVE.md](WEAVE.md).
`LayerBalance.LIVE_SCALE` is 0.12, so a normal run fires the woven volley
on top of the Fusion Core's own payloads. The autopilot floor is measured
with that volley on.
