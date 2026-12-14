# FIX-SHOPDESC: Scrap Shop card description

## What is done

- `src/ui/run_meta_panel.gd`
  - Added `static func shop_card_blurb(def: UpgradeDef, price: int, can_afford: bool) -> String`.
    - Returns `def.description.strip_edges()`.
    - If the description is empty, builds a short summary from `def.effects` keys
      (`"Changes: Chain Window, Score Mult."`), so the body is never empty.
    - If there are no effects either, uses `SHOP_BLURB_FALLBACK`.
    - Appends a blank line (`SHOP_BLURB_GAP`) and the unchanged price line
      `"%d scrap  ·  BUY|SHORT"`.
  - The shop branch of `refresh()` now calls `shop_card_blurb(...)`.
  - Shop cards pass `dense = true` to `_card()`: the copy label uses
    `SHOP_DESC_PX` (15), enables `clip_text`, and drops to `SHOP_DESC_MIN_PX`
    (13) when the body is longer than `SHOP_DESC_WRAP_CHARS` (110). Boon cards
    keep their previous single-blurb rendering.
  - All tunables are consts at the top of the file. Pricing, stock, reroll and
    input handling are untouched.

- `tests/ui/test_shop_card_desc.gd` (+ `.uid`) with exactly the named tests:
  - `test_shop_blurb_includes_description`
  - `test_shop_blurb_keeps_price_and_afford_line`
  - `test_shop_blurb_never_empty_without_description`
  - `test_every_upgrade_tres_has_description`

## Test results seen

Named file (`tools/run_tests.sh -gselect=test_shop_card_desc.gd`):
- 1 script, 4 tests, 4 passing, 233 asserts, 0.508 s.

Neighbouring wiring file (`-gselect=test_run_loop_wiring.gd`):
- 7/7 passing, 84 asserts (real Main scene shop prompt still buys and launches).

Upgrade data: 110 files in `data/upgrades/`; `grep -L '^description = "'` returns 0
missing. Every shipped `UpgradeDef` already has a description, so
`test_every_upgrade_tres_has_description` takes the stronger branch and asserts a
non-empty description for each (plus a non-empty body and the blank-line split
from `shop_card_blurb`). No upgrades had to be listed as missing.

Whole suite:
- The single `timeout 2400 tools/run_tests.sh` run reached
  `tests/stage/test_track_world.gd` and then hit the 2400 s wall (no failures were
  printed before the kill). This sandbox takes longer than 2400 s for the suite in
  one process; the whole-sector autopilot/sim tests dominate.
- To prove every script still passes without exceeding the 2400 s wrapper, the
  same suite was run as three `-gdir` chunks covering every top-level directory,
  each under `timeout 2400`:
  - assets, audio, boss, bosses, bullets, combat, components, core, data, enemies,
    gpu_fx, helpers, integration, levels, pickups, player:
    193 scripts, 785 tests, 782 passing, 3 pending (GPU: RenderingDevice
    unavailable), 31,265 asserts, exit 0, 323 s.
  - run, sim, skins, stage: 61 scripts, 227 tests, 227 passing, 12,075 asserts,
    exit 0, 1,587 s.
  - tools, typing, ui, upgrades, vfx, weapons: 154 scripts, 727 tests, 727 passing,
    43,840 asserts, exit 0, 14 s.
  - Combined: 408 scripts, 1,739 tests, 1,736 passing + 3 intentional GPU-only
    pending, 0 failures/errors.

## What is left

Nothing for the ticket. Changes are uncommitted. Only `src/ui/run_meta_panel.gd`
is modified; the new test, its `.uid`, and this note are added.

## Assumptions

- The price line format stays byte-for-byte `"%d scrap  ·  BUY|SHORT"` (two
  spaces around the middle dot) so existing expectations keep working.
- The description is stripped of surrounding whitespace before display.
- The effects fallback capitalizes keys (`chain_window` -> `Chain Window`) and
  prefixes them with `Changes: `; it is only used when the description is blank.
- Long shop bodies clip at the 280x220 card and fall back to 13 px; boon cards are
  intentionally unchanged.
- No existing test was edited, skipped or weakened.
