# ECON-1 progress

## Status

Done. `ScrapEconomy` exists as pure, headless-safe shop logic with no UI,
`RunState` or autoload wiring.

## What was built

- `src/run/scrap_economy.gd` (`class_name ScrapEconomy`, `extends RefCounted`).
  - Wallet `scrap:int`, `rerolls_used:int`, `owned_ids: Array[StringName]`.
  - `earn(amount, reason)` tallies earnings per reason and clamps at zero.
  - `price_for(rarity, sector)` reads the `PRICE_TABLE` const
    (`common` 12, `uncommon` 20, `rare` 32) and the
    `SECTOR_PRICE_MULTIPLIERS` curve `[1.0, 1.3, 1.65, 2.05, 2.5]`; sectors past
    the table keep rising by `SECTOR_MULTIPLIER_STEP = 0.5`. Unknown or
    differently-cased rarities normalise to `common`.
  - `reroll_cost()` = `REROLL_BASE_COST (4) + REROLL_STEP (3) * rerolls_used`;
    `new_shop()` resets only `rerolls_used`.
  - `can_buy(price)` and `buy(id, price)`; purchases refuse negative or
    unaffordable prices and duplicate ids, and never take scrap below zero.
  - `refund(id)` returns `floor(price_paid * REFUND_RATE)` with
    `REFUND_RATE = 0.5`, using the stored price paid so refunds do not depend on
    the current sector.
  - `interest(rate, cap)` pays `min(floor(scrap * rate), cap)` and adds it to
    the wallet (Balatro style); rates are clamped to 0..1.
  - `to_dict()` / `from_dict()` round-trip wallet, reroll count, owned ids,
    prices paid and the per-reason earnings tally as JSON-friendly data.
- `tests/run/test_scrap_economy.gd` with exactly the named tests:
  `test_prices_scale_with_sector`, `test_reroll_cost_escalates_and_resets`,
  `test_purchase_rules`, `test_interest_is_capped`, `test_state_round_trip`.
- Godot-generated `src/run/scrap_economy.gd.uid` and
  `tests/run/test_scrap_economy.gd.uid`.

## Test results observed

- Focused run: `tools/run_tests.sh -gselect=test_scrap_economy.gd`
  - 1 script, 5 tests, 5 passing, 0 failing, 63 asserts.
- Whole suite: `tools/run_tests.sh`
  - 288 scripts, 1150 tests, 1147 passing, 0 failing, 3 pending/risky.
  - The 3 pending tests are the pre-existing `tests/gpu_fx/test_neon_storm.gd`
    rendering cases ("RenderingDevice is not available"); GUT exits 0 with
    them pending, and they are unrelated to ECON-1.

## Assumptions / notes

- Added `pay_reroll()` as a small helper that spends the next reroll at
  `reroll_cost()` and returns the cost (0 and no state change when
  unaffordable); the ticket only required `reroll_cost()`, and this keeps the
  escalation test and a later shop UI using one path.
- `sector` is treated as 1-based (`sector <= 1` uses the first multiplier).
- Prices are rounded with `roundi`, so the curve is monotonic for every tier.
- No existing files were edited; no registration/autoload/scene/project changes
  were made. Wiring the economy into a shop belongs to a later WIRE ticket.
