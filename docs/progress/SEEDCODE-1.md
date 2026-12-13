# SEEDCODE-1 progress

## Done

- Added `src/core/seed_code.gd` (`class_name SeedCode`, `extends RefCounted`,
  all-static) with:
  - `encode(desc: Dictionary, modifier_table: Dictionary) -> String`
  - `decode(code: String, modifier_table: Dictionary = {}) -> Dictionary`
  - Uppercase base32 from a 32-symbol `ALPHABET` that excludes `I`, `O`, `0`
    and `1`; body grouped in fours, followed by a separate two-character
    checksum (FNV-1a 32-bit, 10 bits of checksum).
  - Payload: 7 base32 symbols for a 32-bit seed, one symbol packing
    mode (normal/pressure/daily) plus pressure (0..8), one symbol for the
    modifier count, then one table-provided symbol per modifier id.
  - Decode accepts lowercase, spaces and dashes, and maps the excluded
    look-alikes (`I`/`1` -> `L`, `O`/`0` -> `Q`) before validating.
  - Returns `""`/`{}` on malformed input, bad checksum, unknown mode/pressure,
    unknown or duplicate modifier symbols, missing modifier ids, and table
    tokens that are not a single alphabet symbol.
  - Decode without a table returns the raw modifier symbols as ids; when a
    (non-empty) table is passed, unknown symbols are rejected.
- Added `tests/core/test_seed_code.gd` with exactly the four named tests:
  `test_encode_decode_round_trip`, `test_checksum_catches_typos`,
  `test_codes_are_short_and_unambiguous`,
  `test_unknown_modifier_id_is_rejected`.
- Godot generated `src/core/seed_code.gd.uid` and
  `tests/core/test_seed_code.gd.uid`; both are kept.

## Tests I ran

- `timeout 600 tools/run_tests.sh -gselect=test_seed_code.gd`
  - 1 script, **4/4 tests passing**, 25 asserts, 0 failures.
- `timeout 900 tools/run_tests.sh`
  - 288 scripts, **1149 tests, 1146 passing**, 3 pending/risky, 0 failures,
    0 errors, 49098 asserts, 436 s.
  - The 3 pending tests are the pre-existing headless
    `tests/gpu_fx/test_neon_storm.gd` cases that need a RenderingDevice
    (`test_impulse_semantics_match_cpu`, `test_status_reports_backend`,
    `test_backend_is_gpu_when_device_available`). They predate this ticket and
    are not related to `SeedCode`.

## Assumptions / notes

- Seeds are encoded as unsigned 32-bit values (`0..0xFFFFFFFF`); negative or
  larger seeds are rejected, which covers the Daily Run's `< 1e9` range and the
  title seed field.
- The modifier id table is a `Dictionary` of `id -> single base32 symbol`
  owned by the future wiring ticket. The format itself has no opinion about
  which modifiers exist.
- Nothing is registered, autoloaded or wired: this ticket only creates the
  two new source files plus their `.uid` files. No existing file was edited.
- Import/test runs left untracked generated `.import`/`.uid` artifacts outside
  this ticket's lease; they were removed so only the assigned files remain.

## Left

- WIRE ticket: choose the real modifier table and use `SeedCode` from the
  title/run UI.
