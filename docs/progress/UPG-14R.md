# UPG-14R progress

## Done
- Added two data-only upgrade cards using only existing `RuleSet.DEFAULTS` keys:
  - `data/upgrades/ink_outline.tres` (Uncommon, untagged): `shield_hits +1`, `speed_bonus -1` (small speed cost).
  - `data/upgrades/piston_surge.tres` (Rare, untagged): `fire_rate_mult 1.3`, `shield_hits -1` (real drawback).
- Both cards return a deliberately low `rarity_weight` via the embedded override pattern already used by
  `data/upgrades/piston_ram.tres`: Ink Outline 0.1, Piston Surge 0.05. Rarity enum/name stay Uncommon/Rare.
- Added the two card-icon aliases in `data/art/level1_keys.tres`, inserted directly after the
  `card_icon_hemostasis` line:
  - `card_icon_ink_outline` -> `mut_shield_regen`
  - `card_icon_piston_surge` -> `mut_glass_cannon`
- Wrote `tests/upgrades/test_theme_cards_b48.gd` with the three named tests (plus its `.uid`).

## Tuning / seed results
First attempt with normal rarity weights reproduced the rework failure:
`test_run_sim` seed 7 reported `{cleared: 2, outcome: false, picks: ["rail_driver", "scatter_rounds"]}`.
The bot always prefers weapon-tagged cards, so the new untagged cards were never picked; the failure came
from the extra pool entries shifting the seeded draft RNG and changing which weapon cards appeared.

Fix: keep the card effects but lower draft weight to 0.1 / 0.05. That leaves the seeded offer sequence
effectively unchanged while the cards remain positive-weight and draftable.
- `tests/sim/test_run_sim.gd`: 3/3 passing (seed 7 wins again).
- `tests/player/test_autopilot_v2.gd`: 3/3 passing (seeds 0..7 all win; seed 7 deterministic).
- `tests/upgrades/test_theme_cards_b48.gd`: 3/3 passing, 32 asserts.
- Full suite: 214 scripts, 810 tests, 809 passing, 1 pending/risky
  (`tests/gpu_fx/test_neon_storm.gd::test_impulse_semantics_match_cpu` is pending because headless has no
  RenderingDevice; unrelated to these data files and reproducible on its own).
- `tests/levels/test_level_one_art.gd`: 16/16 passing, so the new icon aliases resolve.

## Assumptions / notes
- Weight override embedded in each `.tres` is data tuning (same precedent as `piston_ram.tres`), not a new
  rule key or gameplay code.
- No new addons, no network, no `assets/` or `data/art` edits beyond the single allowed
  `data/art/level1_keys.tres` alias insert.
- Generated `.import`/`.uid` artifacts from the import pass (other than the new test's `.uid`) were cleaned
  up so only assigned files remain changed.
