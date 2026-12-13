# WIRE-RUN: run loop and meta-progression

## Done

- `RunState.TOTAL_SECTORS` is 5. A normal run plays `level_1` through `level_5`.
  Event windows that used to end at sector 2 now end at sector 4, and Final
  Beacon is sector 4 only, so `EventLibrary.pick` still returns an event on
  every sector.
- `RunMeta` (`src/run/run_meta.gd`) is the glue `RunController` calls. It builds
  a `SectorGraph`, pays `ScrapEconomy` from `LootRoller` (weights taken from
  `RarityRoller.weights_for`, and every kill also calls `RarityRoller.roll`),
  opens a `ShopInventory` shop (paid from `ScrapEconomy`) or a `BoonOffer`
  between sectors, keeps picks in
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
- A boss that warps out is not a kill: no drops, no `boss_defeated`, no loot.
  An earlier sector still clears. The final boss has to be killed. A
  final-sector escape is a loss and does not enter endless, even with
  `--endless`. `#408` already writes `RunHistory` once from `_end_run` and
  shows it once on the end screen; this branch reuses those calls.
  `AccessibilityOptions` is still unused by the live loop, so it stays unwired.

## Skipped

- Death still ends the run. `CheckpointPlanner.respawn_penalty` is stored on
  the end-of-run stats (`checkpoint_score_mult`) but is not applied, because a
  mid-run respawn would break the existing "a death finishes the run" contract.
  The player sees the saved sector on the scrap readout and the end screen.
- `EventLibrary` stays a data table. Its sector caps moved with the five-sector
  run, but route events are still the graph's boon stop, not a separate event
  screen.

## Tests

`tests/run/test_run_loop_wiring.gd` drives `main.tscn`: five levels, loot and
scrap on a kill, autoplay shop then rest relic, the human shop prompt, a
profile unlock, an endless wave that spawns, and a final-boss escape that
ends the run as a loss.

The headless autopilot sim (`tests/helpers/run_sim.gd`) takes the same first
route between sectors, so a five-sector replay of stage 1 still shops, rests
and keeps relics. Seeds 0-7 still win.

Full suite after rebasing onto `#408`: 389 scripts, 1668 tests, 1665 passing,
3 pending (the existing Neon Storm cases that need a RenderingDevice), 0 failing.
