# NUMFMT-1: NumberFormat display helpers

## Status: done

Added a standalone, headless-safe display formatter. No existing file was
edited; no scene, autoload, registration or project setting changed.

## Files

- `src/ui/number_format.gd` (new): `class_name NumberFormat`, `RefCounted`,
  all-static.
- `tests/ui/test_number_format.gd` (new): the four named GUT tests.
- `.uid` files for both, created by the Godot import pass.

## API

- `grouped(n: int, sep: String = ",") -> String`: thousands separators and a
  leading `-` for negatives; custom separator (including empty).
- `compact(n: int) -> String`: K/M/B suffixes, one decimal below 100 of a unit
  and none above, with rollover so `999999` becomes `1.0M`, never `1000K`.
- `clock(seconds: float) -> String`: `M:SS` below an hour, `H:MM:SS` above.
  Negative input clamps to `0:00`; whole seconds are floored.
- `percent(frac: float, decimals: int = 0) -> String`: fraction scaled to a
  percentage clamped to 0..100, with fixed decimals and the `%` sign.

All constants (separator, suffixes, unit, decimal threshold, minute/hour
conversion) sit at the top of the file. No engine clock, RNG or Node tree is
used.

## Assumptions

- `percent` returns the display string including `%` (`0.725` at one decimal is
  `72.5%`), matching how the existing UI writes percentages.
- Exact halfway tenths use round-half-to-even so the spec example
  `compact(1250)` is `1.2K`; whole units use standard rounding.
- `1000` is below 100 of a unit, so it formats as `1.0K` per the literal rule.
  `999` stays unsuffixed.

## Tests run

- `timeout 900 tools/run_tests.sh -gselect=test_number_format.gd`
  - 4/4 tests passed, 39 asserts, 0 failures.
  - `test_thousands_separators_and_negatives`,
    `test_compact_suffixes_round_correctly`, `test_time_formatting`,
    `test_percent_is_clamped`.
- `timeout 900 tools/run_tests.sh` (whole suite)
  - 310 scripts, 1270 tests, 1267 passing, 3 pending/risky
    (`tests/gpu_fx/test_neon_storm.gd` skips because RenderingDevice is not
    available headless), 54466 asserts, exit 0.

The import pass also generated unrelated untracked `.uid`/`.import` files and
`.godot/` content; none of those are part of this ticket's changes.

## Left

Nothing for NUMFMT-1. Wiring the helpers into the HUD belongs to a later WIRE
ticket.
