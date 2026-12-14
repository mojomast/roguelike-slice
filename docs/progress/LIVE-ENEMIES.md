# LIVE-ENEMIES: live enemy size tiers (brutes, elites, giants)

Worktree: `/tmp/live-enemies` (detached from 7b68f5c). Local commit only; the
planner integrates. Routing: Claude Sonnet 5.5 (spans enemies, components and
core hooks).

## Goal

Enemies spawn at one of four size tiers, all driven by data:

| Tier | Scale | HP x | Tempo x | Points x | Scrap | Notes |
|---|---|---|---|---|---|---|
| normal | 1.0 | 1 | 1 | 1 | 0 | untouched path |
| brute | 1.3-1.6 | 2.0 | 0.9 | 2.0 | 2 | rank-gated roll |
| elite | 1.5-1.8 | 1.8 (= `ELITE_HP_MULT`) | 0.95 | 2.5 (= `ELITE_POINTS_MULT`) | 3 | the director's elite flag; keeps gold tint, Essence Orb |
| giant | 2.0-2.5 | 5.0 | 0.7 | 5.0 | 8 | occasional, one at a time |

Each sized enemy also gets: a short growth tween plus a lifetime pulse, anger
(low HP enrage), ally eating (buff, heal, growth), tier flash, a scaled but
capped hitbox, an HP bar, bigger death FX and gibs, and fair lane limits.

## Contract: owned files

New (all mine):

- `src/enemies/enemy_size_def.gd` (`EnemySizeDef`, one tier's numbers)
- `src/enemies/enemy_size_table.gd` (`EnemySizeTable`, tier list, roll chances, lane/limit numbers, auto eligibility)
- `src/enemies/enemy_size_pick.gd` (`EnemySizePick`, a rolled tier + scale)
- `src/enemies/enemy_size_roller.gd` (`EnemySizeRoller`, seeded roll + lane limits; state owned by GameWorld)
- `src/enemies/enemy_devour.gd` (`EnemyDevour`, pure prey selection)
- `src/components/enemy_size.gd` (`EnemySize` component: grow, pulse, anger, buff, hitbox, tempo)
- `src/components/enemy_hp_bar.gd` (`EnemyHpBar`, drawn bar node)
- `src/enemies/enemy_size_fx.gd` (`EnemySizeFx`, cosmetic mailbox for gore scale)
- `data/enemy_sizes/size_table.tres`, `brute.tres`, `elite.tres`, `giant.tres`

Small edits to existing files (hooks only):

- `src/enemies/enemy_def.gd`: `size_cap` field (-1 auto, 0 none, 1 brute, 2 giant).
- `src/enemies/enemy_factory.gd`: optional 5th arg `size: EnemySizePick`. With no pick the build is byte-identical to before (hitbox and sprite unscaled), so existing elite tests hold.
- `src/components/entity.gd`: `tempo` (dt multiplier, 1.0 default).
- `src/components/world_context.gd` (shared contract): additive `devour_handler`.
- `src/core/game_world.gd` (shared contract): roller wiring, tier spawn, devour, tier death rewards, scale-aware cull, `scrap_handler`.
- `src/core/run_controller.gd`: set `world.scrap_handler` to `meta.scrap.earn`.
- `src/vfx/gore/gore_system.gd`: read `EnemySizeFx.death_scale` for droplet and gib counts (cosmetic only).
- `data/enemies/{mine,rivet_mine,platelet_mine,steam_vent,turret,bone_turret,marrow_turret}.tres`: `size_cap = 0`.

Not touched: existing tests, ARCHITECTURE.md, BACKLOG.md, EventBus, StageDirector
schedule, assets.

## Contract: tests (all new, `tests/enemies/`)

- `test_enemy_size_table.gd`: data loads, scale bands (brute 1.3-1.6, elite 1.5-1.8, giant 2.0-2.5), elite HP/points equal the factory constants, auto eligibility rules, rank gating.
- `test_enemy_size_roller.gd`: same seed gives the same picks, rank 0 rolls none, giant/brute caps, min gap, lane overlap downgrade, y clamp, RNG draws are constant per call.
- `test_enemy_size_component.gd`: growth tween and pulse, hitbox cap and crispness, tempo, anger, buff expiry.
- `test_enemy_devour.gd`: prey rules (tier, hp, range, serial order), eat cap and cooldown, heal, growth cap.
- `test_enemy_size_world.gd`: GameWorld integration: tier spawn stats, score/scrap on kill, bar, cull pad, devour removes prey without score, deterministic double run.
- `test_enemy_size_sim.gd`: autopilot sector sim on levels with sized enemies (still clears), no growth in `ctx.enemies` leaks.

Done = these pass under `tools/run_tests.sh` and the whole suite still passes.

## Design constraints

- Deterministic: one `SeededRng` child (`"enemy-size"`) from the sector rng; each roll always draws a fixed number of values; no draw touches another stream.
- Hot path cheap: `EnemySize.tick` does O(1) work; devour scan runs every 6 ticks only for eater tiers, over `ctx.enemies`, no allocation in the steady state. Hitbox shape updates only while growing or when scale changes.
- Autopilot: bot already reads `Hitbox.radius`; hitbox radius is capped (`max_hitbox_radius`) and lane limits keep a gap.
- Level 1 early game (rank < 1) rolls no brutes or giants.

## Status

See "Progress" below (updated as work lands).

## Progress

- [ ] contract written (this file)
