# ART-HITFLASH345 progress

## Done

- Added `assets/level3/fx/build_hit_flash.py`, a deterministic pure-Python
  standard-library builder with fixed seeds and data-block-driven palettes,
  counts, sizes and contact-sheet layout.
- Generated bespoke single-frame 64x64 RGBA hit flashes:
  - `assets/level3/fx/hit_flash.png`: wet blood-red/pink organic burst with an
    ivory core.
  - `assets/level4/fx/hit_flash.png`: flat-colour comic POW starburst with a
    thick dark ink outline and cyan/magenta/yellow cel shapes.
  - `assets/level5/fx/hit_flash.png`: hot hive-amber spark burst with a
    hexagonal core and hexagonal shards.
- Generated `assets/level3/fx/hit_flash_contact.png`, showing all three sprites
  side by side at 4x over dark and mid-grey panels.
- Added `assets/level3/fx/NOTES_hit_flash.md` with rebuild instructions, the
  meaning of `HITFLASH_OUT`, and style notes.
- Added `tests/assets/test_hit_flash_345.py` with the four required test names.

## Test results observed

Command run from the repository root:

```sh
timeout 900 python3 -m unittest tests.assets.test_hit_flash_345 -v
```

Result: all 4 tests passed in 5.679 seconds.

- `test_sizes_match_level1` — ok
- `test_transparent_corners_bright_centre` — ok
- `test_three_styles_differ` — ok
- `test_build_is_deterministic` — ok

The GUT suite was not run, per the ticket instruction; this art-only ticket's
python unittest was the requested local verification.

## Left

Nothing left inside this ticket. Wiring the new art keys through `data/art` or
level data remains outside the lease and was intentionally not done.

## Assumptions

- Because the builder writes into three different level folders, `HITFLASH_OUT`
  is treated as an alternate asset-tree root. A redirected build writes
  `<root>/level3/fx/...`, `<root>/level4/fx/...` and `<root>/level5/fx/...`.
- The contact sheet is deterministic output and is covered by the determinism
  test together with the three sprites.
- The neighbouring Python asset tests, not GUT scene tests, are the applicable
  style for this art-only python unittest.
