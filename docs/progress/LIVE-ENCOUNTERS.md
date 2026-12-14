# LIVE-ENCOUNTERS — integration contract

One feature branch for a coordinated change to enemy sizes, boss arenas, wave
continuity and in-play training. Each subsystem's contract and named GUT tests
live in its `LIVE-{ENEMIES,BOSSES,WAVES,TRAINING}` note.

Integration owns this note, BACKLOG.md, ARCHITECTURE.md, conflicts between the
four contracts and incoming main, and any required autopilot tuning in
`src/player/autopilot.gd` and its steering helpers. No existing test changes.
Acceptance: integrated GUT (including `test_run_sim.gd` and the four sets of
contract tests), `tools/balance_report.gd` for all five levels on seeds 0–7,
static site extractor/build/size checks, and a browser smoke test. Compare
real seeded gameplay and live training before and after; keep media out of Git.

Browser render budget: `src/vfx/{vfx_profile,glow_setup,post/post_stack}.gd`,
`src/typing/view/typing_view.gd`, `tests/vfx/test_web_budget.gd` and UID.
Avoid idle full-canvas copies, multi-pass glow, refraction and desaturation
on WebGL. Retain combat cues, active flash limits, all desktop profiles and
the fixed 60 Hz simulation. Verify the browser profile, active and idle post
passes, `test_post_stack.gd`, `test_typing_view.gd` and the release web smoke.

Integration boundary: `src/core/{game_world,run_controller}.gd`,
`tests/tutorial/test_practice_isolation.gd` and UID. Scripted practice must
not get the new timed supplies or random body-size rolls, even after a long
wait. The next ordinary run restores both automatically.

## Verification so far

Balance reports for levels 1–5, seeds 0–7, all won. A headless autopilot
campaign of seeds 0–7 also won; the widest measured spawn gap was 4.02s
(seed 7) and every mid-boss resumed waves within 3s. Contract tests for
sizes, the muzzle guard, live waves, training, Type Pew flight and the web
budget passed locally. The full GUT suite and a fresh web export run in CI.
