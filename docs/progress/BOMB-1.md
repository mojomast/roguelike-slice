# BOMB-1: Screen-clear bomb rules

## Done

- Added `src/combat/bomb_rules.gd` (`class_name BombRules`, `extends RefCounted`),
  a standalone, headless-safe rule object for the screen-clear bomb:
  - `configure(start_stock, max_stock)`, `stock()`, `add(n)` (clamped to
    `[0, max_stock]`).
  - `use(now_s)` returns `{ok, clear_radius, iframes_until, damage}` and refuses
    on empty stock or while a bomb is active for `ACTIVE_S`.
  - `set_auto_bomb(on)` and `on_lethal_hit(now_s)` spend
    `AUTO_BOMB_PENALTY` stock to save a life when enabled and affordable.
  - `reset_run()`, `to_dict()` / `from_dict()`.
  - Small read-only helpers used by callers/tests: `max_stock()`,
    `is_active(now_s)`, `iframes_until()`, `auto_bomb_enabled()`.
  - No time or RNG access; callers pass `now_s` so results are deterministic.
- Added `tests/combat/test_bomb_rules.gd` with exactly the four required tests:
  - `test_bomb_clears_bullets_and_grants_iframes`
  - `test_bomb_stock_and_cap`
  - `test_auto_bomb_on_lethal_hit_option`
  - `test_cannot_bomb_while_active`
- Godot created `src/combat/bomb_rules.gd.uid` and
  `tests/combat/test_bomb_rules.gd.uid`; both are kept.

No existing file was edited. Wiring into `GameWorld`, the HUD, input or the pickup
bomb is deliberately left to a later WIRE ticket.

## Tests seen

- Named file:
  `timeout 600 tools/run_tests.sh -gselect=test_bomb_rules.gd`
  - 1 script, 4 tests, **4/4 passed**, 31 asserts, 0.416 s.
- Whole suite: `timeout 900 tools/run_tests.sh`
  - 358 scripts, 1541 tests, **1538 passing**, 3 pending/risky (the known
    `tests/gpu_fx/test_neon_storm.gd` RenderingDevice tests, unavailable
    headless), 82683 asserts, 775.244 s. No failures.
  - Exit was clean apart from Godot's usual exit-time ObjectDB/resource leak
    warnings.

## Constants and assumptions

- `ACTIVE_S = 0.6`: one bomb at a time; a second press inside the window is
  refused and costs nothing.
- `CLEAR_RADIUS = 4096.0`: measured from the player, it covers the whole
  1280x720 playfield, so "screen clear" reaches the corners and beyond.
- `IFRAMES_S = 1.5`, returned as an absolute `iframes_until` deadline.
- `BOMB_DAMAGE = 6`: matches `GameWorld.BOMB_DAMAGE` today, kept local so this
  module stays standalone.
- `AUTO_BOMB_PENALTY = 2`: an automatic save burns two charges, so it costs more
  than a deliberate bomb and needs at least two in stock.
- `on_lethal_hit` also starts the active and iframe windows; it refuses while a
  bomb is active so one lethal frame cannot double-spend.
- `reset_run` restores the configured stock and clears the windows but keeps the
  auto-bomb toggle, which is treated as a player setting rather than run state.
- `from_dict` is tolerant of missing/malformed keys and clamps stock to the saved
  maximum.

## Left / follow-ups

- WIRE ticket: call `BombRules.use` from the bomb input, cancel
  `BulletField.Team.ENEMY` within `clear_radius`, apply `damage` through the
  normal hit path, set player `Health.invulnerable_time`, and feed
  `on_lethal_hit` before death handling.
- The first test import created untracked `.import` files for existing art and
  `.uid` files for some pre-existing scripts outside this lease. They were left
  untouched; no tracked file changed (`git diff HEAD` is empty).
