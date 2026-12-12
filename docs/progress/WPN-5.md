# WPN-5: Mine Layer missile variant (data + tests)

## Done

- `data/patterns/player_mine_drop.tres`: one slow SINGLE shot at 160 deg
  (backward-left and a little down), speed 130. Its inline `BulletDef`
  (`player_mine`) carries damage 3.0, radius 26, lifetime 4.2 s,
  `accel = -60` and `min_speed = 12`, so the mine brakes to a near stop and
  then lingers. The bullet def is embedded in the pattern because
  `data/bullets/` is outside this ticket's lease; no new art key is introduced
  (`sprite_key = "bullet_player"`).
- `data/weapons/mine_layer.tres`: PROJECTILE, `player_mine_drop`, cooldown
  0.9 s, damage 3.0, `options_fire = true`, `muzzle_vfx = "missile_launch"`,
  `impact_vfx = "explode_medium"` (all existing VFX ids).
- `data/upgrades/mine_layer.tres`: Rare (rarity 2), **untagged**, rewires
  `missile_weapon` to `mine_layer`. Keeping it untagged leaves the seed-7
  weapon draft in `tests/sim/test_run_sim.gd` unchanged.
- `data/art/level1_keys.tres`: one alias
  `card_icon_mine_layer -> mut_bomb_plus`, inserted directly after
  `card_icon_iron_options` so parallel tickets do not collide.
- `tests/weapons/test_mine_layer.gd` (+ Godot-generated `.uid`) with exactly:
  - `test_mine_layer_loads`
  - `test_mine_layer_drops_slow_lingering_mines`
  - `test_mine_layer_card_rewires_missile_slot`

## Design notes / assumptions

- The mine is a PROJECTILE so the existing `BulletDef` fields (`accel`,
  `min_speed`, `lifetime`, `radius`, `damage`) drive the drift and linger with
  no code changes. It still fires from the MISSILE slot because the card
  rewires `missile_weapon`.
- `options_fire = true` is set as specified. Note that the current
  `WeaponSystem` missile path passes only the ship origin (`[origins[0]]`);
  making options physically lay mines would require a `weapon_system.gd`
  change, which is outside this data-only ticket.
- The level-one icon reuses the existing `mut_bomb_plus` image, so no new PNG
  or asset-contract row is needed.
- Godot's import pass generated `.import` files under `assets/` during the
  test run; they were removed again. The final diff contains only the
  assigned files (plus the Godot-generated test `.uid`).

## Test results

- Named file: `tools/run_tests.sh -gselect=test_mine_layer.gd`
  - 3/3 tests pass, 40 asserts.
- Whole suite: `timeout 900 tools/run_tests.sh`
  - 98 scripts, 370 tests, 370 passing, 8241 asserts.
  - `tests/sim/test_run_sim.gd` still passes all 3 tests, including the
    seed-7 full-run weapon draft.

## Left

- Nothing outstanding for the data/test contract.
- Optional follow-up (new ticket): let the MISSILE slot use option origins so
  `options_fire` is observable in play.
