# EVO-AUD-2 — VoiceBudget

## Done
- Added `src/audio/voice_budget.gd` (`VoiceBudget`, RefCounted, pure/headless-safe):
  - Tiers 1-7 declared as consts (`TIER_CRITICAL_WARNING` .. `TIER_COSMETIC`).
  - `request(hook, tier, now_s, key, length_s = -1.0)` returns `{play, steal_voice_id, coalesced_count}`.
  - Global voice cap default 24 (`DEFAULT_MAX_VOICES`), per-tier caps (`TIER_CAPS`, overridable with `set_tier_cap`).
  - Coalescing of repeated requests for the same key within `DEFAULT_COALESCE_WINDOW_S` (0.04 s), with cumulative `coalesced_count` stored on the live voice (`coalesced_count_for(voice_id)`). Empty key disables coalescing.
  - Voices expire by `now_s` (`prune`, `active_count`, `active_count_in_tier`).
  - Stealing picks the lowest-priority (highest tier number) unprotected voice, oldest first on ties; never steals tier 1-2 and never steals a more important tier than the incoming request.
  - Cosmetic pitch variation via `varied_pitch(rng, base_pitch, spread)` consumes only the caller-supplied seeded `RandomNumberGenerator`.
- Added `tests/audio/test_voice_budget.gd` with the three named tests.
- Godot generated `.uid` files for both new scripts.

## Test results
- `timeout 600 tools/run_tests.sh -gselect=test_voice_budget.gd`:
  3/3 tests passed, 130 asserts.
- `timeout 2400 tools/run_tests.sh`: 2262 tests, 2258 passing, 4 pending
  (GPU-only Neon Storm x3, pre-existing stage 3 pending test), 0 failing.
  Exit code 0.

## What is left
- No wiring: `AudioDirector` integration is a later WIRE ticket (new-files-only lease here).

## Assumptions
- First request for a key plays and reports `coalesced_count: 0`; repeats inside the window return `play: false` and the cumulative repeat count.
- Coalescing window is anchored to the first accepted request's timestamp.
- A small `TIME_EPSILON` (1e-6 s) makes an exact window boundary inclusive despite binary float subtraction.
- Equal-tier requests may steal the older voice; a request cannot steal a strictly more important tier.
- Default voice lifetime is 0.2 s when the caller passes no `length_s`.
