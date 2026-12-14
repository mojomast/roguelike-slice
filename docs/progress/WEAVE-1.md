# WEAVE-1 progress: composable weapon layers

## Done

- Added a weave beside the Fusion Core. Weapons stay `WeaponDef` resources.
  Layers live in `data/layers/` and load through `LayerLibrary`.
- Shipped 8 patterns, 8 behaviors, 6 elements, 8 triggers, 15 element
  reactions (every pair), 14 named combos, 28 weapon binds, 7 essence binds
  and 9 mods. Every resource has a `blurb` / `tagline` that
  `LayerLibrary.describe()` returns for a tutorial.
- `LayerStack` merges layers with caps (2 patterns, 4 behaviors, 3 elements,
  3 triggers, per-layer stack caps). The first pattern stays. Unknown ids
  and extra save keys are ignored (`v: 1`). The run snapshot schema is
  unchanged; the live stack is rebuilt from the Fusion Core and slotted mods.
- `LayerSim` is a pooled extra volley (48 shots, recursion 3, chain 4, 24
  damage events per tick). It runs only when `LayerBalance.live_scale()` is
  above 0. The shipped scale is 0, so kill timing and the pinned autopilot
  seeds are unchanged. `--weave-live` turns the volley on.
  `--weave=<combo|demo|layer,layer>` locks the bar.
- Burn, poison and bleed deal damage through `WorldContext.damage`. Burn plus
  poison combusts. Shock plus freeze shatters. The other pairs are in
  `data/layers/reactions/`. Freeze does not change enemy movement.
- `WeaveHud` draws the combo name and glyphs, centered just above the typing
  ticker so it clears the power bar (including the art HUDs at y=650), the
  caption plate and the fusion panel.
- Tests: `tests/weapons/test_weave.gd` (composition, stacking, reactions,
  caps, save round-trip, and a 30-trial fuzz). `tools/run_tests.sh
  -gselect=test_weave.gd` passed, and so did `tests/ui/test_ui_layout.gd`.

## Live volley (follow-up)

- `LayerBalance.LIVE_SCALE` is 0.12. A normal run fires the woven volley.
  `--weave-live` still forces scale 1 for a film. Volleys are at least 0.18 s
  apart (`VOLLEY_GAP`) and a volley is at most 5 shots, so a beam cannot fill
  the pool of 48.
- Every fifth power capsule walks a fixed ladder (pierce, burn, fork, shock,
  poison, helix, then onward). Drafted upgrades with a `LayerModDef` slot
  that mod; every other draft slots one layer from a fixed table.
- `GameWorld.setup_run` clears those grants, because sim runs do not all go
  through `RunController`'s `run_started`.
- The stock laser bind is a beam with no pierce. Pierce is the first capsule
  layer, so `test_laser_beam_hits_only_the_first_enemy` still describes the
  unupgraded beam.

Measured with weaving on, random policy, sectors 1-5:

| Seeds | Result | Named combos |
|---|---|---|
| 0-7 | 8/8 wins | every seed lit Sun Lance, Plasma Fan, Combustor, and Glacier Needle. Seeds 1 and 4 also lit Plague Garden |

`tests/player/test_autopilot_v2.gd` seeds 0-7 all win, and seed 7 is deterministic.
`tests/sim/test_run_sim.gd` seed 7 still wins and still drafts a weapon card.
Mean lives lost on the campaign stayed under 0.13 per sector.

## Left

- Nothing in this ticket. Pickup spawning and tutorials are other workers;
  they can call `WeaveMods.slot(id)` and `LayerLibrary.describe(id)`.

## Failed

- The first bar placement sat on the art-set power bars (y=650). Moved it
  above the typing ticker. The layout test now includes those bars.
