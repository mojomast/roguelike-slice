# EVO-WPN-CHRONO: Chrono Fracture behaviour (A10)

## Done

- Added `src/weapons/archetypes/behaviours/chrono_fracture_behaviour.gd`
  (`ChronoFractureBehaviour extends ArchetypeBehaviour`), new file only.
- The behaviour records a bounded ring buffer of fire events (position, aim,
  tick, damage, charge stage, source attribution and nearest target at fire
  time) and replays entries after a fixed tick delay. Each replay buffers one
  spawn request in `outputs()` (`{kind, pos, vel, damage, ttl, ...}`) and
  submits an attributed generation-1 `EffectEvent` through `ctx["budget"]`
  with `archetype_id`, `source_id`, damage and `payload.echo = true`.
- Echoes are flagged (`echo` on ctx and output, `payload.echo` on the event).
  Echo-flagged fire inputs are rejected before recording, and an echo event
  derived into `chrono_echo_spawn` again is refused by `EffectBudget`'s
  self-cycle check.
- Implemented both evolutions authored in `data/archetypes/chrono_fracture.tres`,
  selected by id on the behaviour and tuned from the def's `params`:
  - `palimpsest_protocol`: charged fires set a single bounded stamp instead of
    extending history; the stamp replaces the next replay at
    `overwrite_damage_scale` (0.6), with the def's `history_events` (16) and
    `replay_delay_ticks` (45).
  - `last_tuesday_paradox`: uses the def's `history_events` (12) and
    `echo_damage_scale` (0.45); a replay echo kill advances the oldest
    unplayed echo to the next tick, capped by `advance_cap` (1) per replay and
    without recording the kill.
- `on_charge_stage` honours the def's `charge_affinity` (TRANSFORMS): each
  charge stage adds `CHARGE_WINDOW_BONUS` history slots up to the hard cap
  `MAX_HISTORY_EVENTS` (24); stage values are clamped and shrink-trimmed.
- Documented the narrow behaviour ctx contract at the top of the file. The
  behaviour never touches GameWorld, wall clock, global RNG or nodes, and takes
  the caller's RNG/budget/tick through ctx. All collections are bounded
  (history 24, outputs 32, one stamp, delay clamped to 1..120 ticks).
- `snapshot()` emits JSON-safe data (version, evolution ids, charge stage,
  history, stamp, outputs, counters) and `restore()` accepts it, ignores
  unknown keys and clamps restored sizes to the caps. `on_swap(false)` clears
  history, outputs, stamp, charge stage and counters; `on_swap(true)` also
  starts clean.
- Added `tests/weapons/archetypes/behaviours/test_chrono_fracture_behaviour.gd`
  with exactly the four requested test functions, using the real
  `ArchetypeLibrary.load_dir()` definition.
- Added Godot-generated `.uid` files for the two new scripts.

## Test results

- `timeout 600 tools/run_tests.sh -gselect=test_chrono_fracture_behaviour.gd`
  - Passed: 4/4 tests, 554 assertions, 0.426 seconds.
- `timeout 2400 tools/run_tests.sh`
  - Passed: 537 scripts, 2,276 tests, 2,272 passing, 4 risky/pending,
    116,657 assertions, exit code 0.
  - The 4 pending entries are the three RenderingDevice-unavailable Neon Storm
    tests and the documented stage-3 chronological-waves pending test.
- Godot's import generated untracked `.png.import` side files in
  `docs/progress/`; those were removed so only the lease files remain changed.

## Left

- Runtime wiring (attaching the behaviour to a weapon slot, applying
  `outputs()` spawn requests, feeding real fire/tick/kill contexts and charge
  stages) is intentionally left to the coordinator's WIRE ticket.
- No existing file, scene, autoload, input map, project setting, asset, data
  file or existing test was edited. All changes remain uncommitted.

## Assumptions

- Base tuning for the proof implementation is const-driven at the top of the
  file: 8 recorded events, 24-tick replay delay, 0.5 echo damage scale, echo
  speed 640 and ttl 1.5, outputs cap 32. Evolution params in the real `.tres`
  override the relevant base values.
- A charged fire in `on_fire` defaults to the current charge stage set by
  `on_charge_stage` when ctx does not supply `charge_stage`; tests pass 0 for
  uncharged fires while a stage is active.
- `palimpsest_protocol`'s stamp applies to the next due replay and its stored
  damage is already scaled by `overwrite_damage_scale` (not scaled again by
  the base echo scale).
- `last_tuesday_paradox`'s advance moves the oldest unplayed echo's due tick
  to `event.tick + 1` when that is earlier than its current due tick; the
  once-per-replay allowance resets whenever `on_tick` emits a replay batch.
- `outputs()` returns buffered spawn requests without draining; callers can
  clear them with `clear_outputs()`. At cap the oldest output is dropped and
  `outputs_dropped_total` increments.
- The caller supplies and advances `EffectBudget.begin_tick` and releases
  secondary reservations for accepted events; the behaviour only submits and
  records non-accepted booking counts.
