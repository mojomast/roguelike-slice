# ART-BOS-L3CORE Progress Note

## Status

Art implementation is complete. The five Level 3 boss weak-point core pulse
strips, their procedural Blender build script, their contact sheet, and the
owned stdlib acceptance test file are in place. The owned unittest passes. The
required whole-suite command was run twice; both attempts were still in the
long simulation-test section when the mandated 900 second timeout stopped them.
No test failure appeared in either attempt (details below), so this is a local
runtime blocker rather than a failing assertion caused by the art.

## Deliverables

- `assets/level3/build_boss_cores_ore.py` — deterministic procedural Blender
  script (`SEED = 3137`) importing `extras_build` image helpers from
  `assets/level1/extras/build.py` and shared palette conventions from
  `assets/level1/_shared/neon_style.py`. It uses no network, addons, or external
  textures. In this pass the shared pulse `base_scale` was raised from `0.90`
  to `0.94` so the cores read more clearly over the bright Level 3 hulls while
  keeping several pixels of transparent margin at the pulse peak.
- `assets/level1/extras/boss_heart_of_the_vein_core.png` — 318x53 RGBA 8-bit,
  six 53x53 frames. Scarlet twin-lobed cardiac membrane and tapered lower cone
  beating around a pink-white hot centre.
- `assets/level1/extras/boss_clot_colossus_core.png` — same format. Bile-amber
  cluster of uneven coagulated lumps swelling around a bright amber centre.
- `assets/level1/extras/boss_plaque_titan_core.png` — same format. Ivory-gold
  calcified octahedron and crossing splinters in a dark plaque socket, flaring
  to a white crystal heart.
- `assets/level1/extras/boss_aneurysm_core.png` — same format. Magenta vessel
  blister straining against a darker membrane ring and vessel struts, with the
  largest bulge in the set.
- `assets/level1/extras/boss_leech_queen_core.png` — same format. Bile-green
  oval brood sac and nucleus orbited seamlessly by six glowing satellite beads.
- `assets/level3/boss_cores_ore_contact.png` — 1180x1640 RGBA 8-bit contact
  sheet. Each of the five sections shows all six frames at 1x and 3x over a
  crop of the matching Level 3 boss sprite, plus a raw strip preview.
- `tests/assets/test_boss_cores_ore.py` — stdlib unittest file. It preserves
  the pre-existing ART-BOS-L12CORE checks in `BossCoresOreArt` unchanged and
  adds the ART-BOS-L3CORE checks in `Level3BossCoresOreArt`. The module-level
  `sizes_and_format()` alias runs the Level 3 contract for AC-001.

## Design notes

- The five cores are distinct in hue and silhouette: scarlet heart, amber lump
  cluster, ivory angular crystal, magenta round blister, and green oval egg with
  orbiting beads.
- Each design layers a dark membrane rim or socket, a saturated emission body,
  a hot inner mass, and a white-hot centre. The centres saturate to white at
  the pulse peak so the weak point reads as the brightest object over the hull.
- The common pulse is `0.5 - 0.5*cos(2*pi*frame/6)`. Scale, emission strength,
  and hot-core size ease in and out symmetrically. Rotating or rocking details
  return exactly to their starting phase, so frame 5 wraps cleanly to frame 0.
- Measured regenerated strips stay centred and inside the frame: peak-frame
  bounding boxes have at least four transparent pixels of margin on every side.
  Example pulse spreads: heart solid pixels 695 -> 902 -> 695 and bright pixels
  73 -> 127 -> 73; leech queen solid pixels 921 -> 1166 -> 921 and bright
  pixels 209 -> 573 -> 209 across frames 0 -> 3 -> 5.

## Render notes

- Command run from the repository root:
  `timeout 900 blender -b --factory-startup -noaudio -P assets/level3/build_boss_cores_ore.py`
- Result: exit 0; script-reported runtime `208.09s`.
- Blender 4.5.17 LTS, `BLENDER_EEVEE_NEXT`, 8 samples, orthographic side-view
  camera onto the XZ plane (`ortho_scale = 2.75`), transparent film, RGBA 8-bit
  PNG output, `Standard` view transform.
- Thirty 53x53 frame renders (five cores times six frames) were stitched with
  numpy through the shared image helpers. Geometry uses only procedural UV
  spheres, extruded XZ polygon prisms, torus rings, and solidify membrane rims.
- Contact-sheet crop centres remain the boss weak-point/front-glow regions:
  heart `(170,158)`, clot `(205,112)`, plaque `(168,110)`, aneurysm `(138,122)`,
  leech queen `(222,112)` in pose 0 of each Level 3 boss strip.

## Test results seen

1. `timeout 1500 python3 -m unittest tests.assets.test_boss_cores_ore -v`
   - PASS, exit 0.
   - Count: **2 tests run, 2 OK** in about 2 seconds.
   - One test is the preserved Level 2 core contract; one is the new Level 3
     core contract. The Level 3 check validates exact dimensions, RGBA 8-bit
     non-interlaced PNGs, transparent backgrounds/corners, non-empty centred
     subjects, bright pixels in every frame, differing pulse frames, solid and
     bright pixel pulse spread, pairwise-distinct cores, and the exact contact
     sheet size/coverage.
2. Direct invocation of the module-level AC alias `sizes_and_format()` — PASS.
3. Supplemental pre-existing duplicate suite
   `timeout 1500 python3 -m unittest tests.assets.test_boss_cores_ore_l3 -v`
   - PASS, exit 0. Count: **1 test run, 1 OK**.
4. `timeout 900 tools/run_tests.sh` — **timeout, exit 124** (first attempt).
   The log reached 221 test scripts; 220 scripts had completed summaries, with
   885 individual tests in those completed scripts passing and no failure text.
   It stopped inside `tests/sim/test_level2_boss_defeats.gd`.
5. `timeout 900 tools/run_tests.sh` — **timeout, exit 124** (second attempt,
   warm Godot import cache). The log reached 219 test scripts; 218 scripts had
   completed summaries, with 881 individual tests in those completed scripts
   passing and no failure text. It again stopped inside
   `tests/sim/test_level1_autopilot.gd`.

The whole-suite blocker is therefore the serial runtime of the pre-existing
simulation-heavy suite in this two-CPU container, not an observed assertion
failure. Editing or weakening those existing simulation tests is forbidden by
the ticket rules, so they were left untouched.

## Cleanup and repository hygiene

- No files were committed.
- Godot generated 676 untracked `.import` and `.uid` files during the import
  and test runs. None belongs to a new `.gd` file owned by this ticket, and the
  ticket forbids Godot `.import` artifacts, so all 676 were removed after the
  runs. `.godot/` remains ignored editor cache and is not part of the diff.
- No data file, music file, level file, shared asset list, audition asset, or
  other system's build script was edited.

## What is left

- The art ticket itself has no remaining implementation work.
- Wiring `core_sprite_key` in `data/bosses/*.tres` to these new sprites and
  updating `docs/ASSET_CONTRACT.md` are explicitly separate tickets and were
  not done here.
- The only open verification issue is completing the whole GUT suite within
  the mandated 900 seconds in this container. Both complete-command attempts
  timed out in pre-existing long simulation tests after hundreds of passing
  assertions/tests and zero failures.

## Assumptions

- `assets/level1/extras/boss_core_warden_core.png` does not exist in this
  checkout. The required 53x53 frame / six-frame strip format was therefore
  taken from the contract row and the existing Level 4/5 boss core strips.
- The ticket's explicit output size (318x53) overrides the contract table's
  generic 2x note for `boss_core_warden_core`.
- The filename collision in `tests/assets/test_boss_cores_ore.py` was handled
  by preserving the pre-existing Level 2 test class byte-for-byte in behaviour
  and appending the Level 3 class, rather than deleting or weakening existing
  coverage.
