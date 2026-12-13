# ART-BOS-L3CORE Progress Note

## Status
Done. Level 3 blood-flesh boss weak-point CORE pulse strips for all 5 Level 3
bosses, the procedural Blender build script, the contact sheet, and the stdlib
acceptance tests are complete and verified.

## Deliverables
- `assets/level3/build_boss_cores_ore.py` — procedural Blender 4.5 script
  importing image helpers from `assets/level1/extras/build.py` (`extras_build`)
  and palette conventions from `assets/level1/_shared/neon_style.py`
  (`neon_style`) without modifying any existing script. Deterministic
  (`SEED = 3137`), no addons, no external textures, no network.
- `assets/level1/extras/boss_heart_of_the_vein_core.png` — 318x53 RGBA 8-bit,
  6 frames of 53x53. Scarlet cardiac core: twin-lobed heart membrane (lobes +
  tapered cone silhouette) beating around a hot pink-white centre, squared-pulse
  "thump" envelope.
- `assets/level1/extras/boss_clot_colossus_core.png` — 318x53 RGBA 8-bit.
  Bile-amber clot core: lumpy cluster of four uneven coagulated blobs swelling
  around a hot amber centre over a dark binding membrane disc.
- `assets/level1/extras/boss_plaque_titan_core.png` — 318x53 RGBA 8-bit.
  Ivory-gold calcified crystal core: angular octahedron shard plus crossing
  splinter shards nested in a 12-sided plaque socket, flaring at the pulse peak
  with a seamlessly looping rocking wobble.
- `assets/level1/extras/boss_aneurysm_core.png` — 318x53 RGBA 8-bit.
  Magenta-rose blister core: swollen vessel blister straining against a darker
  membrane torus ring with crossing vessel struts; bulges harder than the other
  cores (up to +34% scale) with a white-hot pressure point.
- `assets/level1/extras/boss_leech_queen_core.png` — 318x53 RGBA 8-bit.
  Bile-green brood core: oval egg-sac with bright nucleus inside a dark membrane
  halo, orbited seamlessly (one full revolution per 6-frame loop) by six glowing
  satellite beads.
- `assets/level3/boss_cores_ore_contact.png` — 1180x1640 RGBA 8-bit contact
  sheet: one section per core showing all 6 frames at 1x (over a 66x66 crop of
  the matching Level 3 boss sprite centred on its weak-point/front-glow region)
  and at 3x (over a 172x172 nearest-neighbour-upscaled crop), plus the raw 1x
  318x53 strip previews.
- `tests/assets/test_boss_cores_ore_l3.py` — stdlib unittest suite
  (`test_sizes_and_format` method plus the module-level `sizes_and_format` alias
  entry point for AC-001).

## Design notes (distinctness)
- Each core differs from the other four in both hue family and silhouette:
  scarlet heart shape, amber lump cluster, ivory angular crystal, magenta round
  blister, green oval egg with orbiting beads.
- Every core layers a dark membrane rim/socket, a saturated emission body, a hot
  inner mass and a white-hot centre (emission strength up to ~2.65 with the
  `Standard` view transform), so the core is the brightest thing over its hull.
- Pulse is the smooth symmetric loop `0.5 - 0.5*cos(2*pi*frame/6)`: scale,
  emission strength and hot-core size all ease in and out; rotating/rocking
  elements use angles that are exactly zero (or full revolutions) at both ends
  of the loop, so frame 5 wraps cleanly back into frame 0.

## Render notes
- Headless Blender 4.5.17 LTS:
  `blender -b --factory-startup -noaudio -P assets/level3/build_boss_cores_ore.py`
- Engine `BLENDER_EEVEE_NEXT`, 8 TAA render samples, ortho side-view camera
  looking along `+Y` onto the XZ plane (`ortho_scale = 2.75`), transparent film,
  RGBA 8-bit PNG output, `Standard` view transform, no compositor glare pass.
- 30 frame renders (5 cores x 6 frames) at 53x53 plus numpy/PIL-free compositing
  through Blender's own image API; total runtime `318.41s`.
- Geometry is procedural primitives only: UV spheres (smooth), extruded XZ
  polygon prisms (heart cone, crystal shards, vessel struts), a torus membrane
  ring; solidify-modifier membrane rims in `membrane_dark` for silhouette
  definition. No toon shading — pure emission layering suits the wet organic
  blood-flesh level.
- Contact-sheet crop centres (top-down pixels inside pose 0 of each Level 3 boss
  strip, chosen on each boss's glowing weak-point/front region):
  heart (170,158) in 352x320, clot (205,112) in 256x224, plaque (168,110) in
  300x240, aneurysm (138,122) in 280x250, leech queen (222,112) in 288x224.

## Test results
1. `timeout 1500 python3 -m unittest tests.assets.test_boss_cores_ore_l3 -v`
   - PASS: `Ran 1 test in 6.993s`, `OK` (`test_sizes_and_format`).
   - Verifies per strip: exact 318x53 size, PNG color type 6 / 8-bit /
     non-interlaced, transparent background, transparent frame corners,
     non-empty centred subject per frame (tolerance 0.15), at least 20 bright
     (luma >= 220) glow pixels per frame, pulse spread > 40 px in both solid
     pixel count and bright pixel count across the 6 frames, pairwise distinct
     bytes across the 5 cores, plus the contact sheet's exact size and coverage.
2. `timeout 900 tools/run_tests.sh`
   - PASS (exit code 0).
   - **Counts**: 287 scripts, 1145 tests, 1142 passing, 3 risky/pending
     (pre-existing `test_neon_storm.gd` cases that need a RenderingDevice GPU,
     unavailable headless), 49073 asserts, 457.493s.

## What is left
Nothing. Wiring the new `*_core` sprites into `data/bosses/*.tres`
(`core_sprite_key` currently points at `boss_core_warden_core`) and the asset
contract is explicitly a separate ticket — no data files or
`docs/ASSET_CONTRACT.md` were touched.

## Assumptions
- The strips are written only to `assets/level1/extras/` per the ticket (the
  Level 4/5 core tickets additionally mirrored into their level folders; this
  ticket's file lease lists only the extras paths, so no level3 copies were
  kept).
- `boss_core_warden_core.png` does not exist in the repo yet (it is a contract
  row, not a file); the format target (53x53 frames, strip of 6) was taken from
  `docs/ASSET_CONTRACT.md` and the Level 4/5 core strips instead.
- Untracked `.import` files generated for the new PNGs during the Godot test
  run are editor artifacts and were cleaned, matching prior art tickets.
