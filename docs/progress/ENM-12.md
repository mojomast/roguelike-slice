# ENM-12 Progress Note

## What is done
- Added `data/patterns/hornet_spray.tres`: a `FAN` pattern, `count = 5`,
  `spread_deg = 40.0`, `speed = 220.0`, `aimed = true`, using the existing
  `data/bullets/enemy_round.tres` bullet.
- Added `data/enemies/hornet.tres`: `id = hornet`, `display_name = Hornet`,
  `hp = 2.0` (about 2x a dart), `hitbox_radius = 14.0`, `points = 250`,
  `size = Vector2(44, 30)`, and the existing `MoveDef.Kind.DASH` move
  (`velocity = (-320, 0)`, `stop_x = 900`, `dash_delay = 0.9`,
  `dash_speed = 720`). It carries the spray pattern with
  `fire_interval = 2.4` / `fire_delay = 0.45`, so one volley lands while it is
  parked at `stop_x` and before the charge. Not referenced by any stage.
- Added `tests/enemies/test_hornet.gd` (+ Godot-generated `.uid`) with exactly
  the three named tests:
  - `test_hornet_loads_and_builds`
  - `test_hornet_dashes_like_a_lancer`
  - `test_hornet_sprays_before_its_dash`
  The spray test confirms the volley fires from `stop_x`, that it is five
  bullets at about 220 px/s, that the fan spans about 40 degrees with its
  middle bullet aimed at the player, and that the dash follows the spray.

## Sprite key (stand-in rule)
- Intended key: `enemy_hornet`.
- Shipped key: `enemy_lancer` (the closest existing key; same DASH behaviour
  and the same level-1 art resolution path).
- Reason: `enemy_hornet` is not yet listed in `docs/ASSET_CONTRACT.md`, and
  that file is outside this ticket's lease. The
  `tests/skins/test_asset_contract.gd` contract would fail on the undocumented
  key. Once the art ticket adds `enemy_hornet` to the contract and the art
  sets, only `sprite_key` in `data/enemies/hornet.tres` needs to change.

## Test results
- `timeout 600 tools/run_tests.sh -gselect=test_hornet.gd`: **PASS** —
  3/3 tests, 53 asserts, 0.41s.
- `timeout 900 tools/run_tests.sh` (whole suite): **PASS** —
  113 scripts, 415 tests, **414 passing**, 1 pre-existing pending
  (`tests/levels/test_mid_boss_stages.gd::test_stage_1_has_gatekeeper_mid_boss`,
  unrelated to this ticket per `docs/progress/HOOK-3.md`), 9941 asserts,
  71.7s.

## What is left
- Nothing for the code/data contract. The art key swap above is the only
  follow-up, and it belongs to the parallel art ticket.

## Assumptions
- "About 2x a dart" means `hp = 2.0` (the Dart uses the `EnemyDef` default
  `hp = 1.0`).
- "One 5-bullet aimed spread while it holds" is expressed with an emitter
  delay shorter than `dash_delay` and a long `fire_interval`; the hornet
  dashes off screen shortly after, so only one volley is seen per pass.
- The Hornet drops nothing and has no death VFX override, matching the Lancer
  baseline; `death_vfx`/`hit_vfx` keep their `EnemyDef` defaults.
- Headless import generated untracked `*.import` files for existing PNGs under
  `assets/`; these are pipeline artifacts, not ticket edits, and were left
  untouched because `assets/` is outside this ticket's lease.
