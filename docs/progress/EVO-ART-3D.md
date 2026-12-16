# EVO-ART-3D progress: rearview combat VFX

## Done

- Created `assets/rearview/vfx/build.py`, a deterministic Blender 4.5 headless
  Python compositor using fixed procedural constants and the shared level 1
  neon palette. It uses no external textures, fonts, models, network input or
  non-fixed randomness.
- Rendered all required additive-friendly RGBA sprites on transparent
  backgrounds:
  - `reflect_flash.png` and `perfect_reflect_flash.png` (256x256)
  - `charge_orb_1.png`, `charge_orb_2.png`, `charge_orb_3.png` (256x256)
  - `explosion_small.png` (256x256) and `explosion_large.png` (512x512)
  - `player_shot.png` (64x128), oriented up-screen/down-tunnel
  - `reticle.png` and `lock_on.png` (128x128)
- Rendered `contact_sheet.png` (1600x900), compositing all ten effects over
  the existing Neon Reef `tunnel_far.png` vista.
- Wrote `assets/rearview/vfx/NOTES.md` with the design intent, palette,
  file descriptions, rebuild command and tuning notes.
- Wrote `tests/assets/test_rearview_vfx.py` with exactly the ticket-named test
  functions:
  - `test_all_vfx_sprites_exist_with_size_and_alpha`
  - `test_perfect_reflect_and_charge_stages_read_distinctly`
- Kept every generated PNG below the 1.5 MB budget. The largest files at the
  time of testing were approximately 1.32 MB for `contact_sheet.png` and
  252 KB for `explosion_large.png`; the gameplay sprites are much smaller.
- No `.import` files were created. No new `.gd` files were created, so there
  are no `.uid` files for this ticket.

## Test results observed

Fresh Blender rebuild plus acceptance checks, run from the repository root:

```text
$ timeout 900 python3 -m unittest tests.assets.test_rearview_vfx -v
test_all_vfx_sprites_exist_with_size_and_alpha ... ok
test_perfect_reflect_and_charge_stages_read_distinctly ... ok

Ran 2 tests in 6.761s
OK
```

Committed-PNG mode without Blender rendering:

```text
$ REARVIEW_SKIP_RENDER=1 timeout 900 python3 -m unittest tests.assets.test_rearview_vfx -v
test_all_vfx_sprites_exist_with_size_and_alpha ... ok
test_perfect_reflect_and_charge_stages_read_distinctly ... ok

Ran 2 tests in 1.854s
OK
```

The GUT suite was intentionally not run, per the ticket instructions; GitHub
CI runs it on the PR.

## Visual/contract notes

- The perfect reflect flash is structurally distinct from the ordinary flash:
  four concentric circular rings, opposed triangular rings, three long rays,
  nine smaller rays and outer nodes. The ordinary flash uses a sixfold hexagon
  and shorter spokes. The test checks shape difference, radial reach, ring
  strength and total brightness rather than accepting a colour-only swap.
- Charge stages grow in alpha energy, alpha-weighted radius, ring count and
  spark density. Stage 3 has the hottest core and a hexagonal containment line.
- Reticle is cool cyan and open-centred; lock-on is magenta/orange with
  triangular capture geometry, so the state change reads over the tunnel.
- Contact-sheet caption marks are abstract neon bars only; no font or language
  text is baked into the art.

## Assumptions

- `contact_sheet.png` may read the already-committed Neon Reef
  `tunnel_far.png` as its review backdrop; it is only read, never modified.
- The procedural compositor satisfies the ticket's allowance for a
  deterministic Python/Blender compositor. It runs inside Blender and writes
  through Blender image objects, then recompresses the PNG IDAT data without
  altering pixels to stay inside the file-size budget.
- Single effect PNGs (not flipbook strips) are correct because the ticket
  names exact files such as `explosion_small.png` rather than `_strip<N>`
  files.

## Left / blockers

- Nothing left in this ticket's scope.
- No blockers encountered.
