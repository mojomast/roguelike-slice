# EVO-REFL-3 progress

Done:
- Added `src/combat/reflect_chain.gd` (`ReflectChain`): deterministic, caller-supplied `now_s`, with documented top-level constants. `note_reflect(now_s, perfect)` returns `{chain, multiplier, damage_mult, hitstop_frames, energy, charge_accel_s, bonus_score}`; multiplier is `min(1 + 0.25 * (chain - 1), 3.0)`. Perfect reflect grants damage x1.5, 3 hit-stop frames, +10 energy, 0.15 s charge acceleration, and `round(50 * multiplier)` bonus score; normal reflect returns unchanged gameplay values (damage x1.0, zero hit-stop/energy/charge/bonus). `note_miss()` resets the chain; `tick(now_s)` expires it after `CHAIN_WINDOW_S`.
- Extended `src/combat/combat_kit.gd` with `reflect_chain` and `last_reflect`. `resolve_parry` records misses on whiffs; `_reward_parry` calls `note_reflect` on every reflected parry (using `result.perfect`), adds the perfect bonus through the existing score path + `score_changed`, emits `hitstop_requested` for perfect hit-stop, caches a scaled `BulletDef` duplicate for the reflected damage multiplier, and stores the payload in `last_reflect`. Existing parry timing constants, base parry score and rewards are untouched.
- Added named tests in `tests/combat/test_reflect_chain.gd` and `tests/integration/test_perfect_reflect_feedback.gd`.

Test results:
- `timeout 600 tools/run_tests.sh -gselect=test_reflect_chain.gd`: 2/2 passed, 56 asserts.
- `timeout 600 tools/run_tests.sh -gselect=test_perfect_reflect_feedback.gd`: 2/2 passed, 31 asserts.
- `timeout 600 tools/run_tests.sh -gselect=test_combat_kit_wire.gd`: 10/10 passed, 57 asserts.
- `timeout 600 tools/run_tests.sh -gselect=test_reflect_shipped_bullets.gd`: 2/2 passed, 17 asserts.
- `timeout 2400 tools/run_tests.sh`: exit 0, 535 scripts, 2267 tests, 2263 passing, 4 pre-existing pending/risky (3 GPU RenderingDevice skips, 1 stage-3 chronological skip), 0 failures.

Left:
- Nothing for this ticket. Energy and charge acceleration are exposed in the payload for later audio/VFX/HUD/charge tickets; no cross-system wiring was added here.

Assumptions:
- `CHAIN_WINDOW_S` was not numerically specified, so it is a documented constant set to `3.0` seconds.
- `bonus_score` is an integer (`round(50 * multiplier)`) because it lands on the integer score path.
- Because `BulletField.spawn` has no damage parameter, the perfect damage multiplier is applied by spawning from a cached duplicate of `player_shot.tres` with scaled `damage`; normal reflects keep the shared `PLAYER_SHOT` def.
- Hit-stop feedback uses the existing `EventBus.hitstop_requested(ticks)` signal; the full payload is kept on `kit.last_reflect` because there is no existing payload-shaped EventBus signal for audio/VFX/HUD.
