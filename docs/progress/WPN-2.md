# WPN-2: Missile variants

## Done

- `MissileSwarm` now supports four flight patterns, keyed by weapon id:
  - `down` (classic, default; unchanged for `missile`)
  - `two_way` (mirrored up/down pair from one launch)
  - `photon` (slow/heavy; damages the first entity it touches once and flies
    through, then explodes on the next contact)
  - `spread` (bursts into six radial fragments on impact)
- New weapons: `data/weapons/missile_two_way.tres`,
  `data/weapons/missile_photon.tres`, `data/weapons/missile_spread.tres`.
- New photon VFX built only from existing blocks:
  `data/vfx/defs/missile_photon_trail.tres` (line trail) and
  `data/vfx/defs/missile_photon_impact.tres` (glow, spark/smoke emitters, ring,
  distortion, shake, existing `explode_small` hook).
- Two-way and spread reuse the existing `missile_trail` / `explode_missile`
  ids, so no new art keys were added.
- Tests: `tests/weapons/test_missile_variants.gd` with exactly the contract
  names:
  - `test_two_way_launches_up_and_down`
  - `test_photon_pierces_once`
  - `test_spread_bomb_fragments_on_impact`
  - `test_every_missile_variant_names_existing_vfx`

## Test results

- `timeout 600 tools/run_tests.sh -gselect=test_missile_variants.gd`:
  4 / 4 passing, 46 asserts.
- `timeout 900 tools/run_tests.sh` (whole suite):
  58 scripts, 229 / 229 tests passing, 2310 asserts.

## Assumptions and notes

- `WeaponDef` has no string pattern field and is not owned by this ticket, so
  the pattern is read from `MissileSwarm.PATTERNS`, a const map keyed by
  weapon id (with `down` as the fallback). Follow-up: add an exported
  `missile_pattern: StringName` (or `pattern` enum) to `WeaponDef` and read
  that instead; the mapping is isolated in `pattern_for()`.
- Photon fragments are not a thing; the pierce uses `Entity.serial` to avoid
  re-hitting the same enemy while overlapping. Spread fragments get a short
  0.08 s arming delay so they clear the parent's blast point instead of
  detonating in the same tick.
- Spread fragment count (6), damage scale (0.4) and speed scale (0.8) are
  consts at the top of `missile_swarm.gd`.
- No new sprite/art keys are required. The photon look is procedural and reuses
  existing VFX block types and the existing `explode_small` sound hook. If art
  later wants a `torpedo_photon` sprite for the missile body, that is a new key
  for `docs/ASSET_CONTRACT.md`; the current missile body still uses the
  existing `bullet_missile` key.
- Existing `missile` behaviour and the smoke-trail test are unchanged.
