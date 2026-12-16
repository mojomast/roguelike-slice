# EVO-ART-3G progress note

## Done

- Added `assets/level1/projectiles/arch_build.py`, a deterministic Blender 4.5 headless build script for the side-view evolution proof-archetype sprites. It does not edit or replace the existing level 1 `build.py`.
- Rendered the five new PNGs beside the existing level 1 projectile art:
  - `arch_mirror_shard.png` (64x64): compact filled crystalline cluster. This directly addresses the retry-1 rejection: the committed sprite now has alpha coverage 0.434 and a 48x50 alpha bounding box (aspect 0.960), so it no longer reads as a thin sliver.
  - `arch_solar_lance_beam.png` (256x32): continuous orange/white solar beam with cyan edges and braided filaments. Its left and right RGBA edge columns are exactly identical for seamless horizontal tiling.
  - `arch_solar_lance_charge.png` (128x128): horizontal four-point solar charge flare.
  - `arch_graviton_well.png` (256x256): dark inward-spiralling anomaly with a transparent black core.
  - `arch_chrono_echo.png` (96x48): three ghosted offset afterimage copies of a dart bolt.
- Added `arch_contact_sheet.png` (1280x720), placing the new sprites on the review sheet together with the existing player ship and vulcan shot.
- Added `ARCH_NOTES.md` with design notes, palette choices, the re-render command and the no-Blender validation command.
- Added `tests/assets/test_archetype_projectiles.py` using only the Python standard library plus the repository's existing stdlib PNG decoder. It contains exactly the required test names:
  - `test_archetype_projectile_sprites_exist_with_size_and_alpha`
  - `test_four_archetypes_have_distinct_side_view_silhouettes`

## Test results observed

Required committed-PNG check:

```sh
REARVIEW_SKIP_RENDER=1 timeout 900 python3 -m unittest tests.assets.test_archetype_projectiles -v
```

Result: both tests passed (`Ran 2 tests ... OK`).

I also ran the same unittest without `REARVIEW_SKIP_RENDER=1`; it re-rendered through Blender into a temporary directory and both tests passed (`Ran 2 tests ... OK`). A separate temporary `ARCH_OUT` render produced byte-identical SHA-256 hashes for all six generated PNGs, confirming the Blender build is deterministic in this sandbox. The GUT suite was not run, per the ticket instructions.

Useful committed-PNG measurements from the passing run:

| file | size | alpha > 16 coverage | bounding box / notes |
|---|---:|---:|---|
| `arch_mirror_shard.png` | 64x64 | 0.434 | 48x50, aspect 0.960 |
| `arch_solar_lance_beam.png` | 256x32 | 0.730 | exact RGBA left/right edge match |
| `arch_solar_lance_charge.png` | 128x128 | 0.382 | 126x106, aspect 1.189 |
| `arch_graviton_well.png` | 256x256 | 0.424 | 198x198, aspect 1.000, hollow core |
| `arch_chrono_echo.png` | 96x48 | 0.115 | 61x17, aspect 3.588 |

All PNGs are far below the 1.5 MB limit (the largest gameplay sprite is about 48 KiB; the contact sheet is about 123 KiB).

## What is left

- Nothing for this art-only ticket.
- The sprites are source art only. Wiring them to archetype weapons, `SkinDef` entries or gameplay scenes is outside this ticket's assigned files.

## Assumptions and constraints followed

- `arch_contact_sheet.png` is intentionally opaque like the neighbouring level 1 review sheets.
- The Solar Lance archetype has two art pieces because the ticket names both a beam body and a separate charge-up flare; the silhouette comparison treats all five sprites strictly rather than dropping the charge flare.
- The test threshold for `arch_mirror_shard.png` remains strict: coverage must exceed 0.08 and its bounding-box aspect must differ from 1.0 by less than 0.65. The art was changed to pass those thresholds; the thresholds were not weakened.
- No existing PNG, `.tres`, test, `assets/level1/projectiles/build.py`, audition asset, level data or shared contract was modified.
- No Godot `.import` files were created for the new PNGs, and no changes were committed.
