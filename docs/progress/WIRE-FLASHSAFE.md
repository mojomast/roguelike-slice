# WIRE-FLASHSAFE: photosensitivity-safe post-stack flashes

## Done

- `src/vfx/post/post_stack.gd`
  - Owns one `FlashLimiter` per instance, created in `_ready()` (not a static).
  - `_on_pulse()` syncs the limiter's reduced mode from
    `AccessibilityOptions.flashes_reduced()` on every pulse, then asks the
    limiter for the allowed intensity before touching the flash half.
  - Chroma handling is left as it was; the limiter only gates the flash.
  - Time source is `Time.get_ticks_msec() / 1000.0` (cosmetic monotonic clock,
    no gameplay RNG or fixed-step state).
  - Tiny read-only accessors for tests: `last_flash_applied()` and
    `applied_flashes()` (bounded history, `FLASH_HISTORY_MAX = 32`).
- `tests/vfx/test_post_flash_limited.gd` (and its `.uid`) with exactly:
  - `test_lone_pulse_is_unchanged`
  - `test_burst_of_pulses_is_capped`
  - `test_reduced_option_caps_every_pulse`

## Behaviour / assumptions

- Default settings, lone pulse: the limiter returns `clampf(flash, 0, 1)` with no
  previous state, so the applied flash equals today's value exactly.
- Burst: at most `FlashLimiter.MAX_FLASHES_PER_SEC` full-strength flashes in the
  rolling window; later ones are softened to `FlashLimiter.SOFT_INTENSITY`.
- Accessibility flash reduction: today `PostStack._on_pulse` fully cut the pulse
  (and existing `tests/ui/test_meta_shell.gd` pins `_flash_peak == 0.0` under this
  option). To keep existing tests and default gameplay identical, the reduced
  path still applies a zero flash; the limiter request still runs and is marked
  reduced, so the reduced test checks every applied value is `<=
  FlashLimiter.REDUCED_CAP` (in practice zero, which is stricter). Changing this
  to a non-zero `REDUCED_CAP` would need a ticket that also updates the existing
  meta-shell assertion, which this ticket may not edit.
- No new sprite keys, so `docs/ASSET_CONTRACT.md` and `data/art/` were not
  touched.
- Gameplay (movement, damage, spawns, scoring, RNG streams) is untouched: only
  post-processing flash intensity changes.

## Tests run (each with `timeout 600 tools/run_tests.sh -gselect=<file>`)

| Test file | Tests | Result |
|---|---|---|
| tests/vfx/test_post_flash_limited.gd | 3 (24 asserts) | pass |
| tests/vfx/test_post_stack.gd | 3 | pass |
| tests/vfx/test_heat_haze.gd | 3 | pass |
| tests/vfx/test_shader_lib.gd | 3 | pass |
| tests/vfx/test_flash_limiter.gd | 4 | pass |
| tests/vfx/test_vfx_coverage_a.gd | 13 | pass |
| tests/vfx/test_vfx_defs.gd | 6 | pass |
| tests/skins/test_asset_contract.gd | 4 | pass |
| tests/levels/test_level_one_art.gd | 16 | pass |
| tests/ui/test_meta_shell.gd | 4 | pass |
| tests/integration/test_feature_hookup.gd | 6 | pass |
| tests/integration/test_player_feel_wire.gd | 11 | pass |
| tests/player/test_autopilot_v2.gd | 3 | pass |
| tests/sim/test_run_sim.gd | 3 | pass |

Per the velocity test rule the full GUT suite was not run in the sandbox; GitHub
CI (ubuntu + windows) is the full-suite gate.

## Left

- Nothing outstanding on this ticket. `AC-099` needs CI to confirm the full
  suite on ubuntu and windows.
