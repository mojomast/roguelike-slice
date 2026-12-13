# WIRE-RUN: run loop and meta-progression

## Done

- `RunState.TOTAL_SECTORS` is 5. A normal run plays `level_1` through `level_5`.
  Event windows that used to end at sector 2 now end at sector 4, and Final
  Beacon is sector 4 only, so `EventLibrary.pick` still returns an event on
  every sector.
- `RunMeta` (`src/run/run_meta.gd`) is the glue `RunController` calls. It builds
  a `SectorGraph`, pays `ScrapEconomy` from `LootRoller` (weights taken from
  `RarityRoller.weights_for`, and every kill also calls `RarityRoller.roll`),
  opens a shop or a `BoonOffer` between sectors, keeps picks in
  `RelicInventory` and applies them as rule patches, records a
  `CheckpointPlanner` boundary after each cleared sector, and hands the world
  to `EndlessDirector` after sector five.
- `RunMetaPanel` is the shop and boon prompt. Keys 1-3 buy or pick, R rerolls,
  Enter continues. Autoplay resolves the same stops without waiting.
- A human death or endless loss writes new `UnlockTracker` ids into
  `profile.cfg` under `unlocks`. `--autoplay` stays read-only. `--endless`
  makes the bot enter endless; a human always does.
- `GameWorld.step_hook` and `hold_victory` let endless spawn without the stage
  director ending the sector on a clear.

## Skipped

- Death still ends the run. `CheckpointPlanner.respawn_penalty` is stored on
  the end-of-run stats (`checkpoint_score_mult`) but is not applied, because a
  mid-run respawn would break the existing "a death finishes the run" contract.
  The player sees the saved sector on the scrap readout and the end screen.
- `ShopInventory` was not in the tree this branch started from. Stock is three
  `UpgradeDef` cards priced by `ScrapEconomy`. Rebase onto main and use
  `ShopInventory` if that module has landed.
- `EventLibrary` stays a data table. Its sector caps moved with the five-sector
  run, but route events are still the graph's boon stop, not a separate event
  screen.

## Tests

`tests/run/test_run_loop_wiring.gd` drives `main.tscn`: five levels, loot and
scrap on a kill, autoplay shop then rest relic, the human shop prompt, a
profile unlock, and an endless wave that spawns.

The headless autopilot sim (`tests/helpers/run_sim.gd`) takes the same first
route between sectors, so a five-sector replay of stage 1 still shops, rests
and keeps relics. Seeds 0-7 still win.
