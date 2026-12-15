# EVO-REFL-2 progress

Done:
- Added `src/bullets/projectile_class_style.gd` (`ProjectileClassStyle`, Resource) with per-kind export fields: `kind`, `shape_key`, `outline_px`, `outline_dash`, `pulse_hz`, `spin_deg_per_s`, `secondary_tint`, plus static `style_for` and `presented`.
- Added `data/vfx/projectile_class_styles.tres` with five entries (CANCELLABLE hex, REFLECTABLE ring + bright outline + pulse, ABSORBABLE diamond + dashed outline + slow pulse, UNREFLECTABLE spike + no pulse + spin, SPECIAL star). Unknown kinds fall back to CANCELLABLE.
- Added `tests/bullets/test_projectile_class_style.gd` with the three named tests.

Test results:
- `timeout 600 tools/run_tests.sh -gselect=test_projectile_class_style.gd`: 3/3 passed, 58 asserts.
- `timeout 2400 tools/run_tests.sh`: 534 scripts, 2266 tests, 2262 passing, 4 pending/risky (pre-existing GPU RenderingDevice and stage_3 data skips), 0 failures.

Left:
- Wiring into BulletField drawing is deferred to a later WIRE ticket; no renderer files touched.

Assumptions:
- `ProjectileClassStyle` doubles as the entry resource type, so the `.tres` root holds `entries: Array[ProjectileClassStyle]` and each entry carries its own `kind` and cue fields.
- Colour (`secondary_tint`) is secondary and excluded from the shape/outline distinction checks.
- Reduced motion zeroes `pulse_hz` and `spin_deg_per_s` while preserving shape, outline width/dash and tint.
