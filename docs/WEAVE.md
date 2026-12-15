# Weave

Orthogonal weapon layers on top of the Fusion Core. Essences and recipes
([FUSION.md](FUSION.md)) are unchanged. A weave says what the gun is made of,
and any mix of those parts still fires.

## Layers

| Kind | At least | What it changes |
|---|---|---|
| Pattern | 8 | The volley's shape: spread, beam, burst, orbit, mine, boomerang, helix, wave |
| Behavior | 8 | How a shot travels: pierce, bounce, homing, split, chain, return, phase, fork |
| Element | 6 | Status on the target: burn (damage over time), shock, freeze, poison, bleed, void |
| Trigger | 6 | On hit or on kill: explode, spawn, lightning, leech, mark, nova (plus implode and swarm) |

Two patterns both apply: counts, speed and spread take the max, and motion
bits (orbit, helix, boomerang, mine, radial wave) combine. Behaviors stack up
to the layer's own cap. Elements and triggers stack the same way.

Caps, so a merge stays readable and bounded:

- 2 patterns (the first stays; a third replaces the second)
- 4 behaviors, 3 elements, 3 triggers
- 48 live woven projectiles, recursion depth 3, 4 chain hops, 24 damage events per tick

## Reactions

Every pair of the six elements has a reaction in `data/layers/reactions/`.
Burn plus poison combusts. Shock plus freeze shatters. The others are in that
folder. A reaction is a burst (and sometimes a few child shots) the first time
both elements are on the same target. It does not replace the elements.

## Named combos

`data/layers/combos/` names a stack when every required layer is present
(Sun Lance, Event Horizon, Plague Garden, and the rest). The most specific
match wins. A stack that matches nothing still fires; the bar shows glyphs
instead of a name.

## Per-run guns

A normal run does not walk the whole capsule catalog. `BuildRecipe` commits
slot A to that seed's featured combo plus one wild layer, and slot B to a
different combo plus a different wild layer. Capsules cycle that short list
and stack copies, so the gun goes deeper on its own recipe. Drafts with no
mod of their own slot a layer from the live recipe. Two seeds therefore
finish on different pairs of guns. The fixed catalog is still what an empty
ladder walks, which is how the combo assembly test moves.

## Where layers come from

- `data/layers/binds/<weapon>.tres` maps a gun. Absorbing it (the Fusion Core)
  merges those layers into the held gun.
- `data/layers/essence_binds/<essence>.tres` maps an infused essence orb.
- `data/layers/mods/<id>.tres` is a pickup or card. `WeaponSystem` does not
  spawn pickups; call `WeaveMods.slot(id)`, or set `upgrade_id` so drafting
  that card slots the mod. `LayerLibrary.describe(id)` is the sentence a
  tutorial reads. Every layer, reaction, combo and mod has one.

## Saves

`LayerStack.to_dict()` / `from_dict()` is versioned (`v: 1`). Missing keys
load as an empty stack. Unknown layer ids and unexpected keys are ignored, so
an older snapshot still loads. The run snapshot stays version 1. Optional
`weapon_slots` stores both guns (upgrades, essences, mod banks). A snapshot
without that key loads its upgrade list into slot A and leaves slot B empty.
The live stack is still rebuilt from the active gun's Fusion Core and mods.

## Two guns

The ship carries two builds. Tab (pad L3) swaps them after a short cooldown.
Each build keeps its own weave layers, mods, fusion essences and drafted
cards. Pickups and mods land on the gun that is up. A draft names the slot
(Tab / L3 switches it) before 1 / 2 / 3 confirms. The first woven volley
after a swap deals element damage at `WeaponRack.ELEMENT_BOOST`.

## Balance

`OverkillHeat` watches damage, fire rate and extra weave copies. A baseline
gun leaves enemy HP and the spawn rate at 1, so a new player fights the
authored sector. A full weave at one copy is that gun, not surplus. Extra
copies raise HP (capped at 1.35) and spawn rate (capped at 1.08). The cap is
below the surplus, so a stacked build is still
ahead of the field.

`LayerBalance.LIVE_SCALE` is **0.12**. A normal run fires the woven volley:
each woven projectile deals that fraction of the weapon's damage, and volleys
are at least `VOLLEY_GAP` (0.18 s) apart so a beam cannot flood the pool.
`--weave-live` forces scale 1 for a film. `--weave=<id>` locks the bar to a
combo id, `demo`, or a comma-separated layer list. `--swap-demo` dresses
Sun Lance on the live gun and Event Horizon on the parked gun, swaps once,
then quits, for a film. The autopilot floor (at
least 6/8, seeds 0 and 7 still winning) is measured with this scale on.
Fusion payloads are untouched.

## How a run assembles combos

The held gun, absorbed guns and infused essences merge their binds. Every
fifth power capsule slots the next layer. A classic sim (`variety_seed` -1)
uses the fixed ladder (pierce, burn, fork, shock, poison, helix, and onward).
A live run shuffles that ladder from the seed and leads with the featured
combo, and queues every weave mod (including ones no card slots) one per
layer step. A drafted upgrade with a `LayerModDef` slots that mod; every
other draft still slots one layer from a fixed table, so a typical offer
adds a layer. `LayerLibrary.describe(id)` is the sentence a tutorial reads.

## Run variety

Live runs set `variety_seed` to the run seed. Drafts weight a region and a
focus (spread, rail, missile, poison, shock or orbit), put one showcase card
in the offer, and in sector 2 a legendary rare. One enemy variant and one
featured pickup rotate per sector. From sector 1, a route with no modifier
takes the seed's mutator. A human who left the title loadout blank starts on
Standard, Vanguard or Salvo from the seed. The bot, and any sim with
`variety_seed` still -1, keeps the classic roller and the classic deck.

## Adding a layer

Add one `LayerDef` tres. A pattern with no motion bits is a forward fan of
`count` shots at `speed`. A behavior picks an existing mode (0 pierce through
7 fork) and sets `count`. An element picks 0 damage-over-time, 1 burst or
2 amplify. A trigger picks 0 explode, 1 spawn, 2 lightning, 3 leech, 4 mark
or 5 nova. Write `blurb`. Tests: `tests/weapons/test_weave.gd`.
