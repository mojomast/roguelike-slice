# BOS-L5E: Forge Core (level 5 end boss, data only)

## Done

- `data/bosses/forge_core.tres` — biomech furnace end boss, id `forge_core`,
  display name "Forge Core". `sprite_key = boss_forge_core`,
  `core_sprite_key = boss_core_warden_core`, size 368x304, hp 380 (between
  Heart of the Vein's 380 and the Dreadnought's 384), 60000 points, four piston
  hull circles around an exposed core (radius 30, unarmoured).
- Three phases, HP thresholds 1.0 / 0.66 / 0.33:
  - Furnace: `forge_core_a` slow wide fan (5 bullets, 76 deg, 150 px/s).
  - Pistons: adds `forge_core_b` aimed bursts (3 x 2, 320 px/s).
  - Overheat: adds `forge_core_c` dense ring (18, 175 px/s, spin 11 deg) and
    cycles all three volleys.
- Two destructible coolant-valve parts (`coolant_valve_top`,
  `coolant_valve_bottom`, 60 hp each, `exposes_core = false`); each vents
  `forge_core_a` on its own timer.
- `data/patterns/forge_core_a.tres`, `forge_core_b.tres`, `forge_core_c.tres`.
- `tests/boss/test_forge_core.gd` with the three named tests:
  - `test_forge_core_builds_from_def` (AC-001)
  - `test_forge_core_has_three_phases` (AC-002)
  - `test_forge_core_has_two_destructible_parts` (AC-003)

Not wired into any stage (HOOK-L5 owns that).

## Test results seen

- `tools/run_tests.sh -gselect=test_forge_core.gd`: 3/3 tests, 83 asserts, all
  pass.
- `tools/run_tests.sh` (whole suite): 193 scripts, 742 tests, 740 pass,
  2 fail. Both failures are caused by files outside this ticket's lease; they
  were green on the baseline commit (verified in a clean worktree):
  1. `tests/skins/test_asset_contract.gd::test_contract_lists_every_key_in_use`
     — "contract documents boss_forge_core". Needs one row for
     `boss_forge_core` in `docs/ASSET_CONTRACT.md` (outside lease).
  2. `tests/levels/test_level_one_art.gd::test_every_contract_key_resolves_from_level1`
     — needs `assets/level1/extras/boss_forge_core.png` (ART-BOS-L5E art,
     explicitly off-limits here).
- Removed the `.import` cache files and foreign `.uid` files the first import
  pass generated; only the delivered files are untracked changes.

## Left / blockers

- `docs/ASSET_CONTRACT.md`: add `| boss_forge_core | 368x304 | 736x608 | 1 |
  Biomech furnace end boss. Hitboxes in data/bosses/forge_core.tres. |` so the
  contract test passes.
- `assets/level1/extras/boss_forge_core.png` from ART-BOS-L5E so level 1's
  search dirs resolve the key.
- See the ticket rule: existing tests are read-only, so both failures are
  reported rather than worked around.

## Assumptions

- "Adds" in the spec is cumulative: phase 2 keeps the wide fan, phase 3 keeps
  both earlier volleys.
- `forge_core_c` is one dense ring whose `spin_deg` supplies the sweep.
- The coolant valves share `forge_core_a` with the hull; they are meant as
  extra targets, not extra pattern content.
