# ART-L5A progress note: Hive Forge track segments 1-2

## Done

- Added `assets/level5/track/_build_a/build.py`, a deterministic procedural Blender 4.5/Eevee builder using numpy compositing and the shared `neon_style` base style.
- Rendered full-length horizontal parallax layers for:
  - `s01_bone_gate` — giant paired rib arches, vertebra discs, wet sinew lashings, copper clamps, chrome piston braces, green-amber furnace glow.
  - `s02_sinew_corridor` — taut foreground/midground sinew cable runs, pulsing muscle bundles, chrome piston towers, oxidised copper fittings, steam plumes and patina highlights.
- Wrote all eight segment PNGs plus `assets/level5/track/_build_a/contact_sheet.png`.
- Added `tests/assets/test_level5_track_a.py` with the required `sizes_and_format()` and `keys_resolve()` acceptance entry points.

## Render notes

- Format matches the level 3 track contract: sky 1920x1080 opaque RGBA; far 960x1080; mid 1728x1080; near 2496x1080; far/mid/near transparent RGBA with 192 art px shared overlap.
- The strip layers are rendered as continuous panoramas spanning both segments, then quantized once and sliced, so consecutive segment overlap pixels are byte-identical.
- Sky tiles are independently seamless horizontal loops. Their palette and lane brightness are closely matched so the transition reads as one world.
- Blender settings: headless Eevee Next, orthographic side camera facing right, 2 render samples, transparent film for strip layers, low-quality fog glow, emission-only procedural geometry. No textures, network access, addons, or external assets.
- Determinism comes from fixed formulas and `det_hash`; there are no time- or machine-dependent random choices.
- Verification render with `LEVEL5_OUT` pointed at a temporary directory reproduced all eight layer PNGs and the contact sheet byte-for-byte (SHA-256 match).
- The complete render took about 69 seconds in this sandbox.
- Combat-lane brightness is capped procedurally for far/mid so the neon protagonist and projectiles remain readable.

## Test results

- `timeout 1500 python3 -m unittest tests.assets.test_level5_track_a -v`: **2 tests passed** (`test_sizes_and_format`, `test_keys_resolve`).
- Directly invoking the required acceptance aliases `sizes_and_format()` and `keys_resolve()`: **passed**.
- `timeout 900 tools/run_tests.sh`: **GUT green — 180 scripts, 702 tests, 702 passing, 15,879 asserts** in 182.899s. Godot exited with rc=0; its shutdown log still printed the repository's usual leaked-object/resource warnings.

## Left / assumptions

- Assumed the level 3 track dimensions and overlap convention are the intended level 5 contract, as stated in the ticket.
- Assumed numpy compositing in Blender's Python satisfies the PIL/numpy requirement, matching the level 3 track builder precedent.
- No shared asset lists, level data, existing tests, `assets/auditions/`, or other art-worker directories were changed.
- Godot-generated `.png.import`, `.gd.uid`, `.gdshader.uid`, and Python bytecode side effects from the test/import pass were removed after the suite; only the twelve leased deliverable files remain changed.
