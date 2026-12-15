# EVO-ART-3E progress note

## Done

- Added `assets/rearview/weapons/build.py`, a deterministic Blender 4.5 headless
  generator using fixed constants, no random numbers, no external assets and no
  network access. It inherits the level 1 neon synthwave palette and evaluates
  the energy effects as procedural RGBA raster passes inside Blender Python.
- Rendered the six weapon-identity sprites:
  - `mirror_engine_orbit.png` (256x256): separated crystalline shards on a
    tilted orbit with an open centre.
  - `solar_lance_beam.png` (128x512): additive vertical beam tile with an
    integer number of phase periods; measured first/last row mean RGBA
    difference was about 0.54 in the committed render.
  - `solar_lance_beam_end.png` (256x256): radial white/orange impact flare
    with a violet pressure ring.
  - `graviton_well_core.png` (256x256): dark compact inward spiral with cyan
    and magenta fall-in lanes.
  - `graviton_well_ring.png` (512x512): large continuous rippled distortion
    annulus with transparent centre.
  - `chrono_fracture_echo.png` (256x256): four separated, offset ghost copies
    of the pointed player bolt.
- Rendered `contact_sheet.png` (1280x720), compositing all four archetypes over
  the Neon Reef tunnel vista with the approved rear-view ship. I visually
  inspected the sheet and individually inspected the four archetype
  representatives.
- Added `assets/rearview/weapons/NOTES.md` with the design rationale, palette
  notes, file inventory and re-render command.
- Added `tests/assets/test_rearview_weapon_fx.py` with exactly the required
  test names. The first test checks existence, exact dimensions, RGBA PNG
  decoding, transparency, coverage, bright cores, PNG size budget, open ring
  centres and Solar Lance top/bottom tile continuity. The second normalizes
  aspect-preserved alpha silhouettes and compares the four archetype
  representatives by Jaccard overlap.

## Test results observed

From the repository root, full Blender rebuild path:

```text
$ timeout 900 python3 -m unittest tests.assets.test_rearview_weapon_fx -v
test_four_archetypes_have_distinct_silhouettes ... ok
test_weapon_fx_sprites_exist_with_size_and_alpha ... ok

Ran 2 tests in 1.663s
OK
```

Committed-PNG/no-Blender path:

```text
$ REARVIEW_SKIP_RENDER=1 timeout 900 python3 -m unittest tests.assets.test_rearview_weapon_fx -v
test_four_archetypes_have_distinct_silhouettes ... ok
test_weapon_fx_sprites_exist_with_size_and_alpha ... ok

Ran 2 tests in 0.927s
OK
```

All generated PNGs are below 1.5 MB. The largest is `contact_sheet.png` at
about 1.33 MB. A second Blender build into a temporary directory produced
byte-identical SHA-256 hashes for every PNG, confirming deterministic output on
this sandbox. No Godot `.import` files or `.uid` files were generated because
this ticket added no `.gd` files and did not run the Godot import pass.

## Left / follow-up

- No gameplay wiring is included; Program A/H integration tickets must choose
  blend modes, scale, rotation/depth projection and lifetime behaviour.
- No GUT suite was run, per the ticket instruction. GitHub CI should run the
  full suite on the PR.
- The beam tile is vertically periodic as authored; any in-engine rotation or
  perspective projection must preserve or account for that axis.

## Assumptions

- The six sprites are presentation primitives, so transparent additive-friendly
  RGBA energy shapes are appropriate even where Graviton Well has a deliberately
  dark core.
- `solar_lance_beam` uses height-wise tiling because the ticket specifies that
  it must tile seamlessly top-to-bottom.
- `graviton_well_ring` is the Graviton silhouette representative in the
  four-way silhouette comparison; the core is a secondary close-range layer.
  Solar Lance likewise uses the beam body as its representative, with the flare
  as its endpoint layer.
- Procedural raster generation inside Blender Python is consistent with the
  existing rear-view pipeline for glows and contact-sheet compositing; no mesh
  or external texture input was needed for these energy effects.
