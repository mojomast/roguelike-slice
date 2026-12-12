# ENM-10: Stalker enemy (data only)

## Done

- `data/enemies/stalker.tres`: new `stalker` EnemyDef.
  - `sprite_key = "enemy_weaver"` (see assumption below; the intended key is
    `enemy_stalker`).
  - `hp = 3.0` (about 3x the dart's default 1.0), `points = 200`, size 44x44,
    hitbox radius 16.
  - `move`: `HOMING_Y` with `velocity = Vector2(-110, 0)` and
    `homing_rate = 1.2` (drifts left, steers y towards the player).
  - `fire_interval = 1.8`, `fire_delay = 0.9`, `telegraph = 0.3`.
  - Patterns: one `stalker_burst`.
- `data/patterns/stalker_burst.tres`: `aimed` single-round pattern using
  `enemy_round`, speed 260, `bursts = 3`, `burst_gap = 0.08`.
- `tests/enemies/test_stalker.gd`: the three named tests.
  - `test_stalker_loads_and_builds`
  - `test_stalker_tracks_player_y`
  - `test_stalker_fires_aimed_bursts`
- Not wired into any stage, per the ticket.

## Test results

- `timeout 600 tools/run_tests.sh -gselect=test_stalker.gd`: 3 passed, 0 failed
  (45 asserts).
- `timeout 900 tools/run_tests.sh`: 397 tests, 396 passing, 1 pending/risky
  (`tests/levels/test_mid_boss_stages.gd::test_stage_1_has_gatekeeper_mid_boss`,
  pre-existing per `docs/progress/HOOK-3.md`), 9225 asserts. All our tests pass.
- Note: the first test run imported the project and left untracked `*.import`
  metadata under `assets/level1` and `assets/level2`; those are Godot import
  byproducts, not edits by this ticket (we touched no `assets/` files).

## Assumptions / notes

- **Sprite key.** The spec names `enemy_stalker`, but that key is not listed in
  `docs/ASSET_CONTRACT.md` (not in this ticket's lease) and no art exists yet.
  `tests/skins/test_asset_contract.gd::test_contract_lists_every_key_in_use`
  and `tests/levels/test_level_one_art.gd::test_every_contract_key_resolves_from_level1`
  iterate every `data/enemies` sprite key. To keep the suite green without
  touching the contract or art, the def uses the closest existing key,
  `enemy_weaver` (a drifting flyer that fires aimed shots). The intended key is
  `enemy_stalker`; swap it in `data/enemies/stalker.tres` once the art and the
  contract entry land, and update the `sprite_key` assertion context in the
  test if it ever pins the key.
- The burst is one aimed round three times (`PatternDef.bursts = 3`,
  `burst_gap = 0.08`); the Emitter re-aims each round at the live player
  position, so the burst tracks the player.
- No code changes were needed: everything is data + tests.
