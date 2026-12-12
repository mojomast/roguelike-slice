# ENM-23: Fibrin Weaver and Macrophage (data-only blood enemies)

## Done

- Added `data/enemies/fibrin_weaver.tres`: HOVER enemy that parks near the
  right edge (`stop_x = 1150`, slow figure-eight) and lays `fibrin_web` every
  3 s after a 1.2 s delay with a 0.5 s telegraph. HP 2.0 (2x a dart), 300
  points.
- Added `data/patterns/fibrin_web.tres`: an 8-bullet FAN, 150 degrees wide,
  90 px/s, heading 180 (left), using the existing `enemy_violet` bullet.
- Added `data/enemies/macrophage.tres`: a 96x96 LINEAR crawler at 60 px/s
  straight left, HP 5.0 (5x a dart), 500 points, no patterns, no emitter.
- Added `tests/enemies/test_blood_enemies_b38.gd` with the three named tests:
  `test_b38_blood_enemies_load_and_build`,
  `test_fibrin_weaver_lays_a_slow_web`,
  `test_macrophage_is_a_slow_tank`.
- Both enemies are data only and are not referenced by any stage or level.

## Sprite keys (art fallback)

The spec's intended keys `enemy_fibrin_weaver` and `enemy_macrophage` are not
in `docs/ASSET_CONTRACT.md` yet and have no art, so the current
`tests/skins/test_asset_contract.gd` would fail. Per the ticket note I used the
closest existing keys instead:

- Fibrin Weaver: intended `enemy_fibrin_weaver`, currently `enemy_weaver`.
- Macrophage: intended `enemy_macrophage`, currently `enemy_clotter`.

Swap the `sprite_key` fields once the art and contract entries land.

## Tests

- Target: `tools/run_tests.sh -gselect=test_blood_enemies_b38.gd`
  - 1 script, 3/3 tests passing, 100 asserts.
- Full suite: `timeout 900 tools/run_tests.sh`
  - 153 scripts, 566/566 tests passing, 13767 asserts.
- No existing test was edited, skipped or weakened.

## Assumptions / left

- "Wide lattice" is represented with the existing `PatternDef.Shape.FAN`
  (150 degree arc, 8 bullets); no new shape or curve field was needed.
- The web bullets drift left at 90 px/s (slower than the 105 px/s Clotter ring).
- Nothing is wired into a stage; a later stage ticket can place these defs.
