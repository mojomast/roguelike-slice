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
