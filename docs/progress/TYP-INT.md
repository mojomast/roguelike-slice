# TYP-INT: typing segment integration

## Done

- Integrated the typing UI into `TypingDirector`: one layer-15 `CanvasLayer`
  owns a `TypingTicker` bound to the live engine and a `TypingWordTags` node.
  They are hidden outside segments, mirror lock/progress/queue state while a
  segment is active, follow carrier positions every fixed tick, clear tags for
  dead carriers, and read the typing text-scale and reduced-motion settings.
- Removed the placeholder word rendering from `TypingCarrier`. Normal carriers
  keep their enemy sprite/fallback; ability carriers have no enemy def and draw
  as golden diamonds.
- Integrated `TypingView`: the director finds the sibling `CameraRig` through
  the new `GameWorld.camera_rig()` hook, builds the lock-on overlay once,
  enters it when grace ends and docking starts, exits it at segment end, and
  ticks it on every director tick. Bare test worlds simply have no camera hook.
- Installed the segment-selected approach class (`lanes`, `lattice`, `veins`,
  `panels` or `hex`) on every carrier. Paths are seeded deterministically from
  the director RNG and target id; carriers evaluate `position_at(age)` and the
  initial position honours lane projection/hex snapping.
- Integrated `GlyphShotField`: each live carrier accumulates its own shot timer
  at `0.35 * segment.glyph_shot_rate * profile.glyph_shot_rate_mult` shots per
  second. Shots fly at 150 px/s, use letters that avoid live word initial
  letters, render in a small world-space `Node2D` using the typing glyph-shot
  art with a procedural fallback, cost a shield hit on arrival through the same
  `_world._player_hit` path as carrier impacts, and award 10 points when a
  reflected shot returns. Unaccepted typed keys try deflection before entering
  the engine, so successful deflections are not mistakes.
- Executed combo-tier rewards through `TypingRewards.on_tier_changed`: tier
  banners emit through `EventBus.typing_banner`, SHIELD rewards refill the
  player's shield component up to the rules cap, MULT_BOOST accumulates in the
  director-owned `mult_bonus`, and the specified abilities arm once as golden
  ability-word carriers.
- Implemented ability completion effects: `mend` grants one shield hit,
  `purge` cancels enemy bullets, `slow` halves carrier approach ageing for six
  seconds, `lance` destroys the two nearest non-ability carriers through the
  completed-word scoring path, and `surge` doubles the chip cash-out of the
  next five completed words.
- Moved typing score cash-out to word completion. Raw word chips are multiplied
  by `(1 + mult_bonus)` and any active surge doubler, then scored through
  `ScoreKeeper.add_kill` like enemy kills. The old end-of-segment lump cash-out
  is gone, so chips are not scored twice. Segment-end stats still report the
  engine's typing score for the typing-mode summary.
- Preserved the existing carrier-impact contract now that glyph shots add a
  second nearby hazard: when a typing impact empties the shield, a short fixed
  overlap grace prevents the same close impact cluster from instantly killing
  the ship. Hits while shield remains still spend shield hits normally.

## Tests run

- `timeout 600 tools/run_tests.sh -gselect=test_typing_integration.gd`
  - 1 script, **10/10 tests passed, 66 asserts**.
  - Includes exactly the ten TYP-INT contract test functions.
- `timeout 600 tools/run_tests.sh -gselect=test_typing_director.gd`
  - 1 script, **11/11 tests passed, 67 asserts**.
- `timeout 900 tools/run_tests.sh`
  - **239 scripts, 957 tests, 956 passing, 35,879 asserts**, exit code 0.
  - 1 pending/risky test remains the pre-existing headless-rendering pending
    case `tests/gpu_fx/test_neon_storm.gd::test_impulse_semantics_match_cpu`
    (`RenderingDevice` is unavailable headless).
  - The seeded autopilot suites, including seeds 0..7, passed in this run.
  - Godot printed its usual shutdown object/resource leak warnings after the
    passing run; there were no test failures.

## Left / assumptions

- No known ticket work remains.
- `echo` is present in the shipped reward table and is still recorded for
  debugging, but is not armed. The ticket explicitly specified behaviour only
  for `mend`, `purge`, `slow`, `lance` and `surge`, and no echo effect is
  defined in the typing design data available to this ticket.
- Ability carriers are extra reward words but still count as live carriers for
  later normal-word spawn pacing; this keeps the live-word cap meaningful while
  allowing the reward spawn itself to appear immediately.
- Lance removes untyped carriers without typing their letters, so it awards
  their completed-word point/chip value and completion facts but does not
  fabricate typed-letter input.
- The overlap grace is a compatibility compromise required by the pre-existing
  carrier-arrival test after glyph shots became real hazards. It only applies
  when the shield reaches zero; partially depleted shields continue to pay one
  hit per impact.
- `docs/TYPING.md` still describes the pre-integration module responsibilities
  in a few places (for example the old carrier placeholder tag). That document
  is outside this ticket's file lease and was not edited.
- The mandated import pass creates `.import` and `.uid` side files for many
  pre-existing assets/scripts. Those generated files are not part of this
  ticket; only `tests/typing/test_typing_integration.gd.uid`, for the new test
  script, is intended to remain in the diff.
