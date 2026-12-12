# BOS-1: Twin Lattice with destructible parts

## Done

- `src/boss/boss_part_def.gd` (new): `BossPartDef` describes one destructible
  piece: `id`, `offset`, `hp`, `hitbox_radius`, `patterns`, `armored`,
  `exposes_core`, `death_vfx`, `art_key`, `art_size` and `fire_interval`
  (plus `telegraph`). All gameplay-relevant values are exported, not magic
  numbers in code.
- `src/boss/boss_part.gd` (new): `BossPart` is a small `Entity` built by the
  factory. It owns its `Health`, an art `SkinnedSprite`, and one `Emitter`
  that cycles its own patterns.
  - Its hurtbox is a `BossPart.PartHitbox` (an inner `Hitbox` subclass)
    parented directly to the boss. `PartHitbox.entity()` returns the part, so
    the existing `GameWorld` shot pass (which only walks direct children)
    lands damage on the part's own `Health`, never the boss pool, without a
    `game_world.gd` change.
  - On death it stops/frees its guns, plays `death_vfx` through the normal
    `VFX.play` path, detaches and zeroes its hitbox, hides, and emits
    `destroyed`.
  - `despawn()` is overridden to go inert instead of `queue_free()`: the boss
    caches its ticker list at ready, so freeing a child there would leave a
    stale reference.
- `src/boss/boss_def.gd`: added `parts: Array[BossPartDef] = []` (default
  empty, so `core_warden.tres` is unchanged).
- `src/boss/boss_factory.gd`: builds one `BossPart` + `PartHitbox` per
  `BossDef.parts` entry. If any part has `exposes_core`, the core hitbox
  starts armoured.
- `src/boss/boss_brain.gd`: BOS-2 choreography kept intact. Added part
  discovery/connection, and `_refresh_core_armor()` so the core is armoured
  during the entrance **and** while any live `exposes_core` part remains.
  Core lookup now prefers the named `CoreHitbox` (needed because a parts boss
  starts with an already-armoured core). Retreat/death also silence part
  guns. `_tick_entrance` now refreshes armour instead of unconditionally
  opening the core.
- `data/bosses/twin_lattice.tres` (new): two arms (`arm_top`, `arm_bottom`,
  both `exposes_core`) plus the boss core, 300 HP core, 90 HP per arm, two
  phases, using the new `lattice_*` patterns.
- `data/patterns/lattice_arm.tres`, `data/patterns/lattice_core.tres` (new):
  arm fan (`enemy_violet`, 3 aimed bullets) and core ring (`enemy_round`,
  12 bullets, spin).
- `tests/boss/test_boss_parts.gd` (new): the four named tests.

## Test results

- `tools/run_tests.sh -gselect=test_boss_parts.gd`: 4/4 tests, 23 asserts.
- `tools/run_tests.sh -gselect=test_boss_choreo.gd`: 4/4 (BOS-2 still green).
- Full `tools/run_tests.sh`: **64 scripts, 250 tests, 250 passing, 0 failing,
  2495 asserts** (baseline was 63 / 246 / 2464). `tests/sim/*` and the
  autopilot seed 0..7 runs are inside that suite and stay green.
- Godot generated `.uid` files for the three new `.gd` files; they are kept.

## Notes / assumptions

- **Twin Lattice is not placed in any level.** Level data is out of this
  ticket's lease; wiring it into `data/levels/` is a follow-up. The Core
  Warden remains the level-1 boss and behaves exactly as before.
- **Art:** no new sprite keys. Arms reuse the existing `enemy_spinner` key
  (in `SkinLibrary.CORE_KEYS` and the asset contract); twin uses the existing
  `boss_core_warden` / `boss_core_warden_core` keys. No new key is proposed.
- The part hurtbox lives on the boss (not under the `BossPart`) solely so the
  unmodified `GameWorld` shot pass sees it. On death it is detached and its
  radius is zeroed; the node stays parented so the boss owns its lifetime.
- `GameWorld._on_damage` still calls its generic `_kill(part)` when a part's
  `Health` dies. With `game_world.gd` out of lease we could not special-case
  it, so a parts boss would also get a small fallback `explode_small` and a
  kill stat for each arm, in addition to the part's own `death_vfx`. Since
  Twin Lattice is not in a level this is not exercised yet; a follow-up that
  owns `game_world.gd` should skip `_kill` for `BossPart` (parts announce
  themselves with `destroyed`). Killing a part routes beat weapons through
  the same `Hitbox.entity()` path and is otherwise correct.
- Whole-run determinism is untouched: parts add no RNG calls; emitters use
  the existing `PatternRunner`/`SeededRng` plumbing.
