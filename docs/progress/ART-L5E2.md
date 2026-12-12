# ART-L5E2 Progress Note — Level 5 Biomechanical Enemies Batch b

## What is done
- Added procedural Blender build script `assets/level5/build_enemies_b.py` (fixed `SEED = 5022`, imports shared PNG I/O, geometry, premultiplied supersample downsampling, outline, and contact-sheet helpers from `assets/level3/build_enemies.py` without modifying any existing script).
- Rendered and saved all three Level 5 biomechanical enemy sprites (8-bit RGBA, transparent background, 2x supersampled Eevee Next at 8 samples, 1px dark silhouette outline `RGBA (10, 14, 11, 255)`) to `assets/level5/` and byte-for-byte identical copies to `assets/level1/extras/`:
  - `assets/level5/enemy_nerve_spitter.png` & `assets/level1/extras/enemy_nerve_spitter.png` (`48x44`)
  - `assets/level5/enemy_bone_turret.png` & `assets/level1/extras/enemy_bone_turret.png` (`48x44`)
  - `assets/level5/enemy_forge_drone.png` & `assets/level1/extras/enemy_forge_drone.png` (`48x44`)
- Rendered `assets/level5/enemies_b_contact.png` (`860x400`) showing all three enemies at `3x` over a busy oxidised-copper/rust biomechanical swatch and `1x` over a split dark / oxidised-biomech swatch.
- Added acceptance test suite `tests/assets/test_level5_enemies_b.py` with `test_sizes_and_format` (`sizes_and_format` alias for AC-001) and `test_keys_resolve` (`keys_resolve` alias for AC-002).

## Render notes
- **Engine & pipeline**: Headless Blender 4.5.17 LTS (`blender -b --factory-startup -noaudio -P assets/level5/build_enemies_b.py`), `BLENDER_EEVEE_NEXT`, 8 TAA samples, 2x supersample downsampled with premultiplied alpha, orthographic side-view camera from `-Y`, transparent film, 1px dark biomechanical outline (`RGBA (10, 14, 11, 255)`).
- **Palette & style**: Biomechanical world — ribbed ivory bone (`bone_ivory` / `bone_mid`), glistening wet sinew (`sinew_wet` / `sinew_deep`, clearcoat `1.0`), high-metallic chrome pistons (`chrome_bright`, metallic `0.92`), oxidised verdigris & warm burnished copper (`copper_oxidised` / `copper_warm`), iron steam vents (`vent_iron` + `steam_glow`), and vivid green-amber bioluminescent cores (`glow_core` / `glow_hot`, emission `2.9` / `4.8`) so every enemy pops clearly over busy biomechanical backgrounds and sits cleanly alongside the neon protagonist.
- **Orientation**: All three sprites are authored in side view facing `+X` (matching `enemy_sniper`, `enemy_leech`, and existing Level 3 enemies so `SkinnedSprite` `flip_h = true` faces left-moving enemies left in gameplay).
- **enemy_nerve_spitter (`48x44`)**: Forward-thrusting bio-pod with a glistening wet-sinew nerve sac under a ribbed ivory-bone cranial cowl, oxidised-copper jaw collar, twin parallel chrome/copper spit barrels at `+X` with poised green-amber spit beads (telegraphing 2-bullet bursts), chrome lower jaw actuator piston, dorsal iron/copper steam vent, bright green-amber homing optic cluster on the brow, and three trailing wet-sinew nerve cords with glowing nodes at `-X`. Subject bbox `(2..45, 6..37)`, centre `(0.490, 0.489)`, `clear=0.609`, `solid=0.316`.
- **enemy_bone_turret (`48x44`)**: Heavy parked emplacement with an oxidised-copper and iron pedestal, splayed bone anchor legs braced by chrome hydraulic shock pistons, ribbed-bone armored cupola over a wet-sinew heart, burnished-copper swivel ring, three fanned chrome/copper barrels at `+24 deg / 0 deg / -24 deg` with glowing green-amber muzzles (telegraphing the slow aimed 3-way), rear steam exhaust chimney, and a bright green-amber targeting optic. Subject bbox `(2..45, 4..39)`, centre `(0.490, 0.489)`, `clear=0.523`, `solid=0.384`.
- **enemy_forge_drone (`48x44`)**: Streamlined swarm flyer with a sharp ribbed-bone prow cone pointing `+X`, bright green-amber furnace slit eye, glowing green-amber furnace core shining through three bone ribcage bars over wet sinew, swept upper and lower oxidised-copper wing-blades with warm copper leading edges and chrome actuator pistons, and twin rear iron/chrome steam-thruster vents with green-amber exhaust plumes. Subject bbox `(2..45, 6..37)`, centre `(0.490, 0.489)`, `clear=0.651`, `solid=0.274`.

## Test results
- `timeout 1500 python3 -m unittest tests.assets.test_level5_enemies_b -v`: **2/2 passed** (`test_sizes_and_format`, `test_keys_resolve`) in `16.734s` (includes fresh headless Blender render to a temp directory, exact size / RGBA 8-bit / transparency / centering / byte-parity checks on both `assets/level5/` and `assets/level1/extras/`, and contact-sheet checks).
- `timeout 900 tools/run_tests.sh`: **730/730 passed** across **189 scripts** (**16368 asserts**, `174.782s`).

## What is left
- Nothing for ART-L5E2. Downstream Level 5 enemy `.tres` definitions, waves, and skin wiring belong to separate tickets.

## Assumptions
- All three sprites follow the repository's `+X` side-view convention (`SkinnedSprite` applies `flip_h = true` for left-flying enemies so they face left in gameplay).
- Untracked Godot `*.import` and unrelated `*.uid` files generated during `tools/run_tests.sh` were removed so only the 10 assigned deliverables remain in the working tree.
