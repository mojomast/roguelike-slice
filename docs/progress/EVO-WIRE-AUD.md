# EVO-WIRE-AUD — VoiceBudget wiring

## Done
- Added `VoiceBudgetProbe` with a tier entry for every stream the director builds, including typing cues. Unknown hooks map to routine impacts (tier 6); future reflect/perfect-reflect and charge-complete/threshold names map to tier 3.
- Added a small `TrackedBudget` adapter that reports the accepted voice id and retires a voice when a legacy per-hook cap replaces its player. `VoiceBudget` itself is unchanged.
- Routed every admitted `AudioDirector.play_at_time` request through one budget instance. Denials and coalesced repeats start no player and do not consume pitch RNG; duck-planner state is rolled back when the budget refuses a request.
- Normal `play()` calls now use the director's processed audio clock. Explicit `play_at_time()` remains the deterministic test/tool path. Pitch variation still uses the director's seeded audio-only RNG.
- Preserved the 24-player pool, per-hook gains/caps/gaps, DuckPlanner behaviour and synth/rendered stream selection. Budget steals and legacy cap steals fade for 15 ms before stopping; a free slot can start the incoming voice during that fade.
- Added the three required tests in `tests/audio/test_voice_budget_wiring.gd`.

## Test results
- `timeout 600 tools/run_tests.sh -gselect=test_voice_budget_wiring.gd`: 3/3 tests passed, 262 assertions, exit code 0.
- `timeout 2400 tools/run_tests.sh`: 542 scripts, 2,289 tests, 2,285 passing, 4 pending/risky, 117,597 assertions, no failures, exit code 0 (754.273 s). The pending entries are the three RenderingDevice-unavailable Neon Storm checks and the existing stage-3 chronological-data check.
- Every existing audio test passed in the full run. The full run's 111 ObjectDB / 10 resource shutdown warnings match the earlier EVO-CAM-1 suite baseline exactly and remain non-failing harness noise.
- `git diff --check`: clean.

## Iteration notes
- The first dense-steal test draft assumed the incoming warning had to reuse the stolen slot. With free physical slots available, the correct behaviour is to fade the old slot while the warning starts immediately in a free slot; the test now checks that and confirms the old player stops.
- A single extra process frame after the fade timer avoids timer/tween callback ordering ambiguity in headless GUT.

## What is left
- Nothing for this ticket. The unrelated import-generated artwork/progress-image `.import` sidecars were removed; the final diff contains only leased files.

## Assumptions
- Existing `ricochet` is a fusion modifier cue (tier 5); dedicated reflect and charge-completion hook names are reserved at tier 3 for their wiring tickets.
- `cancel`, run rewards and typing completion rewards use tier 3; boss/elite warnings use tier 1; death, shield damage and typing mistakes use tier 2.
- Legacy per-hook replacement must also retire the corresponding budget voice, otherwise protected-tier entries could outlive their actual players and reject later requests.
