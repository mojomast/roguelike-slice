# WIRE-META2

LoadoutPresets, DraftBalancer and GhostTrail, wired into a normal run.

## Done

- `MetaGroup` (`src/run/meta_group.gd`) is owned by `MetaShell`, not an autoload.
  Headless writes go under `user://meta_shell_scratch` unless tests set
  `MetaShell.preset_path` and `MetaShell.ghost_path`.
- Title LOADOUT button and L cycle Standard, Vanguard, Salvo, then none.
  The choice is saved with the presets. No selection leaves the classic deck
  and the vanilla first draft.
- A selected preset sets the starting deck (ship), `shot_weapon`, option
  levels and any known modifier patches when the run starts.
- `RunMeta.shaper` reweights shop stock and boon offers. Card drafts go
  through the same balancer. Recent ids are dropped when the pool can still
  fill the offer. Once the build has tags, off-theme cards are dropped the
  same way. The first offer of a fresh run is unchanged.
- `GhostShip` draws a fading afterimage from the live `GhostTrail` and a
  translucent chevron from the saved best-run trail. A new best writes
  `best_ghost.bin`. Bot runs do not.

## Tests

`tests/ui/test_meta_group_wire.gd`

- `test_title_loadout_applies_on_the_next_run`
- `test_balancer_drops_recent_and_off_theme_cards`
- `test_ghost_replays_the_best_run_and_draws_an_afterimage`

## Left

- The ghost is a chevron, not a copy of the skinned ship sprite.
- Resume does not re-apply the loadout on top of the saved upgrades.
