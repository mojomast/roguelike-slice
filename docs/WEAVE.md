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
an older snapshot still loads. The run snapshot format is unchanged: the live
stack is rebuilt from the Fusion Core and the slotted mods.

## Balance

`LayerBalance.LIVE_SCALE` is **0**. The woven volley does not add damage,
projectiles or kill-time changes on a normal run, which keeps the autopilot
floor (at least 6/8, seeds 0 and 7 still winning). Fusion payloads are
untouched. `--weave-live` runs the volley at full scale, and `--weave=<id>`
locks the bar to a combo id, `demo`, or a comma-separated layer list.
Tests call `LayerSim` at scale 1 directly.

## Adding a layer

Add one `LayerDef` tres. A pattern with no motion bits is a forward fan of
`count` shots at `speed`. A behavior picks an existing mode (0 pierce through
7 fork) and sets `count`. An element picks 0 damage-over-time, 1 burst or
2 amplify. A trigger picks 0 explode, 1 spawn, 2 lightning, 3 leech, 4 mark
or 5 nova. Write `blurb`. Tests: `tests/weapons/test_weave.gd`.
