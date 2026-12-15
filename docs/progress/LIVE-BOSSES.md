# LIVE-BOSSES: 2-3x bosses and mid-bosses (workstream 2)

Worktree `/tmp/live-bosses`, detached from `7b68f5c`. Local commits only: no
branch, PR or push. The coordinator integrates by SHA.

## Contract

Goal: every `data/bosses/*.tres` boss and mid-boss (16 defs) draws and fights
2-3x larger, tuned per boss, with hull, weak-point, gun, part and health-bar
geometry that agrees, an arena that never traps the player, and crisp
(nearest-filtered) art.

Design: one data field, `BossDef.body_scale` (default 1.0, shipped 2.0-3.0).
The authored 1x geometry in each `.tres` (size, core, hull circles, guns, part
offsets/radii) stays as it was; `BossDef` helpers return the scaled values and
`BossFactory`, `BossPart` and `BossBrain` read only those helpers. Scaling in
code from one field keeps the lint tests and every 1x default-def test valid.

### Owned files

Code
- `src/boss/boss_def.gd` (new fields `body_scale`, `arena_front_x`, `muzzle_safe_radius`, `hp`-independent helpers)
- `src/boss/boss_factory.gd`, `src/boss/boss_part.gd`, `src/boss/boss_brain.gd`
- `src/boss/boss_sprite.gd` (new): `SkinnedSprite` subclass that re-applies
  `TEXTURE_FILTER_NEAREST` after every `refresh()` (the base class resets the
  filter from the art set, so setting it on a parent does not stick)
- `src/boss/boss_arena.gd` (new): pure arena/envelope math shared by brain and tests
- `src/boss/boss_part_bars.gd` (new): in-world health bars over destructible parts
- `src/ui/boss_bar_markers.gd` (new) and the marker lookup in `src/ui/hud.gd`
  (`_boss_breaks` was hard-coded to 0.6/0.25 for every boss)

Data
- `data/bosses/*.tres` (all 16): `body_scale`, `enter_from`, `core_radius` floor, phase
  `stop_x`/`amplitude`, phase and part `telegraph`, beam warning/width/spacing/interval,
  `arena_front_x`, `muzzle_safe_radius`. `hp` and `fire_interval` are NOT changed:
  existing tests pin the boss HP ratios and some phase intervals, and we do not edit them.

Tests (all new; no existing test is edited)
- `tests/boss/test_boss_scale.gd`: scaled helpers, factory hitboxes/guns/parts match, nearest filter
- `tests/boss/test_boss_arena.gd`: per boss, across every phase: front stays right of
  `arena_front_x`, weak points and guns stay on screen, core reachable from the left,
  clear left lane (no trap), enter_from is off-screen
- `tests/boss/test_boss_muzzle_guard.gd`: guns hold fire when the player is point-blank
- `tests/ui/test_boss_bar_markers.gd`: markers come from each boss's phase thresholds

### Shared / out of scope (needs the coordinator)

- No `EventBus`, `game_world.gd`, `world_context.gd` or `skinned_sprite.gd` edit.
  The HUD finds phase markers by boss display name from the `data/bosses/` defs
  instead of a new signal payload. If a richer payload is wanted later, it is a
  shared-contract ticket (`boss_spawned` carrying thresholds).
- Level art and patterns are untouched. Patterns keep their data; fairness comes
  from the arena clamp, the muzzle guard and boss placement, not pattern edits.
- ARCHITECTURE.md / BACKLOG.md: coordinator owns them (see Handoff).

### Done means

The named tests exist and pass under `tools/run_tests.sh`, the existing
`tests/boss`, `tests/data`, `tests/ui` folders still pass, and the coordinator's
full soak and captures are clean.

## Progress

First commit: all code, data and the four new test files. Green locally:
`tests/boss`, `tests/ui`, `tests/data`, `tests/levels` (485 tests). Not yet run:
the full suite, `tests/sim`/run-sim folders and campaign soaks (coordinator).

Per-boss `body_scale` (arena lane `arena_front_x` 520 unless noted):
gatekeeper 3.0; aneurysm, hive_guardian, hive_mother, leech_queen, plaque_titan,
windup_giant, core_warden, twin_lattice 2.5; clot_colossus 2.25 (sacs at +/-88 limit
vertical room); dreadnought, forge_core, heart_of_the_vein, ink_tyrant, overseer,
seraph_engine 2.0-2.25 (wide part spreads leave little vertical room; vertical
`amplitude` was cut to what keeps weak points on screen, dreadnought front 400-ish).
`scripts` used to retune: rules below, applied once to data (the script is not committed).

Pattern rebalance rule for scale k (ex = k - 1), applied to phases and parts:
- telegraph = min(0.7, old * (1 + 0.2 ex) + 0.05 ex) (parts with none get 0.2 ex)
- beams: interval x (1 + 0.1 ex), warning + 0.12 ex, width x 0.9 (floor 28),
  spacing x (1 + 0.12 ex)
- `muzzle_safe_radius` = 80 + 30 ex
- cooldown (`fire_interval`) deliberately left: existing tests pin it; the extra
  telegraph and the muzzle guard carry the fairness for closer guns.

Entry: `enter_from.x` is capped at 1680 (GameWorld culls enemies past x=1700) and
`BossBrain.RETREAT_X_CAP` = 1690 keeps retreats from being culled mid-warp.

## Handoff

- Soak and captures: coordinator. Watch bosses whose vertical sweep is small
  (overseer, heart_of_the_vein, forge_core, ink_tyrant) for dull movement; raise
  `amplitude` only together with a smaller `body_scale`.
- Suggested ARCHITECTURE.md line (coordinator owns the file): `BossDef.body_scale`
  scales art, hull, core, guns and parts together; `arena_front_x` and
  `muzzle_safe_radius` keep a player lane and stop point-blank volleys; the HUD boss
  bar reads phase ticks from the def by display name (`BossBarMarkers`).
- Possible shared follow-up ticket: carry phase thresholds in `boss_spawned` so the
  HUD does not look bosses up by name.
- Untracked `*.import` files in `docs/progress/` appeared from the import pass and
  are not part of this change.
