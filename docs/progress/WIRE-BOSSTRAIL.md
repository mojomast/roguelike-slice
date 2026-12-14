# WIRE-BOSSTRAIL progress

## Done
- Wired the existing pure `BossBarModel` into `src/ui/hud.gd` for a lagging
  boss-health damage trail. The model is configured normalised
  (`configure(1.0, [], 1)`) and fed the boss fraction from the existing
  `boss_health_changed` handler.
- Added the HUD's own accumulated delta clock (`_boss_clock`, advanced in
  `_process(delta)` next to `_time`) and pass it to
  `set_hp(fraction, _boss_clock)` / `trail_fraction(_boss_clock)`; no wall clock
  is read.
- Added `Hud.trail_rect(bar, trail)`, a pure static helper returning the trail
  rect (same origin/height, width scaled by the clamped fraction).
- `_draw_boss_bar` draws a pale lagging rect (`Palette.BOSS.lightened(0.6)` at
  alpha 0.6) behind the existing fill whenever the trail is ahead of the live
  fraction, so a hit shows a light sliver that eases down. Fill, markers and
  layout are unchanged.
- Reset the model at every place the boss bar hides (`_boss_frac = -1`:
  sector start, boss defeated, boss escaped) and when a new boss spawns.
- Added `tests/ui/test_hud_boss_trail.gd` with the two named tests exactly:
  `test_trail_rect_scales_with_fraction`, `test_trail_lags_behind_a_hit`.

## Tests run and results
Each run: `timeout 600 tools/run_tests.sh -gselect=<file>`.

| Test file | Tests |
|---|---|
| `test_hud_boss_trail.gd` | 2/2 passed (16 asserts) |
| `test_hud.gd` | 4/4 passed |
| `test_hud_readability.gd` | 4/4 passed |
| `test_boss_bar_model.gd` | 4/4 passed |
| `test_asset_contract.gd` | 4/4 passed |
| `test_level_one_art.gd` | 16/16 passed |

## Assumptions
- The trail is cosmetic: no gameplay, scoring, RNG or spawn behaviour changes.
  `_boss_frac` remains the only value the existing fill reads.
- No new sprite keys were added, so `docs/ASSET_CONTRACT.md`, the level 1 art
  aliases and their contract tests are unchanged (still run and green).
- The first test run performed the project import and created the `.uid` for the
  new test file; `.godot/` is not part of the change.

## Left
- AC-099: GitHub CI full suite (ubuntu, windows) is the remaining gate; the
  full suite was not run in this sandbox per the velocity rule.
