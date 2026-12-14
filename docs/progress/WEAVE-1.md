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

## Left

- Nothing in this ticket. Pickup spawning and tutorials are other workers;
  they can call `WeaveMods.slot(id)` and `LayerLibrary.describe(id)`.

## Failed

- The first bar placement sat on the art-set power bars (y=650). Moved it
  above the typing ticker. The layout test now includes those bars.
