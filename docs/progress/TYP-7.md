# TYP-7: typing segments in the running game

## Done

- Added the typing-mode signal block to `src/core/event_bus.gd`:
  segment start/end, letters, mistakes, word and phrase completion, combo
  changes and banners.
- Added `src/typing/typing_carrier.gd`: one word carrier with the required
  `setup()`, `advance()`, `set_progress()` and `distance_to()` API. It owns a
  `SkinnedSprite` built from the carrier `EnemyDef`, falls back to a coloured
  circle when no art resolves, moves through the replaceable `approach`
  Callable (default straight spawn-to-target line) and draws the placeholder
  cyan/white word tag with `ThemeDB.fallback_font`.
- Added `src/typing/typing_director.gd`: TIME segments are sorted and started
  once from their own stage clock. Starting a segment cancels enemy bullets,
  freezes wave ticks, waits through the 1.5 s grace period, despawns remaining
  non-boss enemies without score or drops, docks the ship at `(640, 360)` over
  0.6 s, activates `TypingInput`, creates the difficulty-profiled
  `TypingEngine` and (for an `Autopilot` intent source) the seeded
  `TypingAutopilot`.
- While a segment runs the original intent source is replaced with a neutral
  source, so the ship cannot move, buy or fire while shield and hit handling
  still use the normal world paths. Carriers spawn deterministically from the
  stage RNG on the 700 px ring, update urgency as they close in, score exactly
  through the normal kill scoring path when their word completes, and use the
  normal player-hit path at 36 px.
- Tier rewards are tracked with `TypingRewards`: SHIELD entries refill shield
  hits immediately, banners are emitted, and ABILITY/MULT_BOOST entries are
  recorded for the later executor ticket.
- Segment completion removes carriers, deactivates input, restores the saved
  ship position and intent source, emits the stats dictionary and cashes the
  engine score out through `ScoreKeeper.add_overflow()`.
- `src/core/game_world.gd` now owns `var typing: TypingDirector`, creates and
  wires it in `setup_run()`, and skips only `director.tick()` while
  `typing.tick(dt)` reports an active segment. Bullets, enemies, pickups,
  player hit resolution and the player tick still run.
- Added `tests/typing/test_typing_director.gd` with exactly the eleven ticket
  test names. The tests build real headless `GameWorld`s, use a temporary
  settings path, restore the previous settings afterwards, and drive fixed
  `world.step(1/60)` ticks.

## Test results

- `timeout 600 tools/run_tests.sh -gselect=test_typing_director.gd`:
  **11/11 passed**, 67 assertions.
- Final full run: `timeout 900 tools/run_tests.sh`: **894/895 passed**;
  the remaining test was the pre-existing pending/risky
  `tests/gpu_fx/test_neon_storm.gd::test_impulse_semantics_match_cpu`
  (`RenderingDevice is not available` in the headless sandbox). 229 scripts,
  29,053 assertions, exit code 0. This included every seeded autopilot sim.

## Assumptions and decisions

- The 1.5 s enemy grace and 0.6 s docking are preparation states. The typed
  segment duration starts when the ship reaches the centre and the first
  carrier can spawn.
- `glyph pacing` is `segment.glyph_shot_rate * profile.glyph_shot_rate_mult`;
  `Settings.typing_speed_scale` scales carrier approach speed and typing-bot
  WPM as the ticket specifies.
- The initial banner text is the constant `TYPE TO SURVIVE`; reward banners
  come from their reward resources.
- MID_BOSS_PHASE and BOSS_PHASE segment definitions are filtered out here, as
  assigned to the later boss ticket.
- Ability and multiplier rewards are only recorded on the director
  (`recorded_abilities`, `recorded_mult_boosts`), not executed.

## Left / known issues

- No production-data typing segments exist yet, so normal stages are expected
  to remain byte-for-byte behaviourally unchanged; the full-suite autopilot
  sims confirm this.
- The placeholder carrier tag is intentionally simple and remains for the
  later typing UI ticket to replace.
