# EVO-REFL-1 progress

Done:
- Added `src/combat/projectile_class.gd` (`ProjectileClass.Kind`: CANCELLABLE, REFLECTABLE, ABSORBABLE, UNREFLECTABLE, SPECIAL; static can_reflect/can_cancel/can_absorb/label).
- Appended `interaction` to `BulletDef` (default `ProjectileClass.Kind.CANCELLABLE`; existing defs without the field keep that default).
- Set shipped enemy bullet classes: enemy_round/enemy_violet/enemy_curve REFLECTABLE, enemy_big ABSORBABLE, enemy_needle CANCELLABLE.
- `ParryWindow.try_parry` accepts `interaction := -1`; uses ProjectileClass when >= 0 and falls back to legacy `REFLECTABLE` names otherwise.
- `CombatKit.resolve_parry` passes `def.interaction`; `enemy_bullets()` rows include `interaction` alongside `kind` and `pos`.
- Added named tests in `tests/combat/test_projectile_class.gd` and `tests/integration/test_reflect_shipped_bullets.gd`.

Test results:
- `timeout 600 tools/run_tests.sh -gselect=test_projectile_class.gd`: 2/2 passed, 36 asserts.
- `timeout 600 tools/run_tests.sh -gselect=test_reflect_shipped_bullets.gd`: 2/2 passed, 17 asserts.
- `timeout 2400 tools/run_tests.sh`: exit 0, 533 scripts, 2263 tests, 2259 passing, 4 pending/risky (pre-existing GPU/stage-data skips), 0 failures.

Left:
- Nothing. Autopilot never parries, so pinned sims were unchanged.

Assumptions:
- Parry timing constants, reward values and score values untouched.
- UNREFLECTABLE and SPECIAL return false for cancel/absorb/reflect; REFLECTABLE and ABSORBABLE can be cancelled and absorbed; CANCELLABLE only cancelled.
- `enemy_bullets()` keeps existing keys and only appends `interaction`.
