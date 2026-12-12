# Level 1 Track — Far & Mid STRIP Layers (`TRK-FARMID` / `TRK-NEON`)

## Neon revision pass (TRK-NEON)
- Replaced all brown/soot/rust silhouette fills and wires in `s03_foundry_intake`, `s04_foundry_stacks`, and `s05_coolant_trench` with deep night indigo/near-black metal fills (`(0.008, 0.004, 0.024)` / `(0.011, 0.006, 0.032)`) and neon violet/magenta/cyan emissive trim.
- Added bright magenta and electric cyan lower-deck conduit rails and industrial vent/pipe strips below the bullet lane (`z < -3.85`, art `y > 900`) so `s03`–`s05` read as cohesive neon synthwave while `y 180..900` stays strictly below 70% value (`<= 180/255`).
- All 16 `far` and `mid` chunks now have `0.0%` brown pixels and `s03`–`s05` carry `5.9%–6.5%` bright magenta/cyan pixels (`11%–30%` of non-transparent pixels).

## What was rendered
Procedural headless Blender 4.5 (`BLENDER_EEVEE_NEXT`, 4 samples, transparent film, orthographic camera, `FOG_GLOW` compositor pass) rendering both Level 1 track STRIP layers as continuous full-track panoramas in each layer's own scroll space, stitched with `numpy` from padded horizontal tiles (`128 px` bleed per side for seamless glare across tile joins), and sliced into the 8 segment chunks with exact `192 art px` pixel-identical neighbour overlaps:

- **`far` (scroll factor `0.25`, panorama `7776x1080`, 2 padded tiles of `4144x1080`)**:
  - `s01_neon_gate/far.png` (`960x1080`) — LVL-1 neon synthwave dual jagged mountain ridges (violet/cyan wireframes, dim magenta echo, horizon at `z = -0.85`).
  - `s02_neon_boulevard/far.png` (`960x1080`) — mountain ridges tapering into distant neon spires and approaching industrial horizon.
  - `s03_foundry_intake/far.png` (`960x1080`) — dark indigo stepped industrial skyline, blast-furnace domes, viaduct girders, and bright magenta/cyan lower-deck conduit strips.
  - `s04_foundry_stacks/far.png` (`960x1080`) — dark metal hyperboloid cooling towers and twin smokestack batteries with violet/magenta/cyan neon rim lighting.
  - `s05_coolant_trench/far.png` (`960x1080`) — dark industrial silhouettes transitioning from magenta/violet to electric cyan coolant conduit rails.
  - `s06_storm_front/far.png` (`960x1080`) — fractured monolithic data-arches in night slate with upper-sky glitch bands and forked data-green lightning.
  - `s07_storm_eye/far.png` (`960x1080`) — storm monoliths, high-altitude lightning/glitch slices, transitioning toward wine-maroon arena silhouettes.
  - `s08_core_arena/far.png` (`2400x1080`) — symmetrical Core Citadel cathedral buttresses and lower reactor ribs centered on the parked end-clamp viewport (`x = 60..80` wu).
- **`mid` (scroll factor `0.50`, panorama `13440x1080`, 4 padded tiles of `3616x1080`)**:
  - `s01_neon_gate/mid.png` (`1728x1080`) — LVL-1 neon synthwave city skyline with cyan/violet tower frames, window bands, magenta crowns, and skybridges.
  - `s02_neon_boulevard/mid.png` (`1728x1080`) — denser neon downtown skyline transitioning toward industrial gantries.
  - `s03_foundry_intake/mid.png` (`1728x1080`) — dark indigo intake structures with neon violet X-bracing, cyan cables, magenta crane masts, and bright lower-deck neon rails.
  - `s04_foundry_stacks/mid.png` (`1728x1080`) — dark metal industrial stacks, boiler frames, magenta/cyan rims, and slung neon power cable.
  - `s05_coolant_trench/mid.png` (`1728x1080`) — lower-profile dark coolant fin stacks with bright cyan coolant indicator bars and lower-deck neon conduits.
  - `s06_storm_front/mid.png` (`1728x1080`) — leaning broken data-pylons, horizontal glitch bands, and forked lightning.
  - `s07_storm_eye/mid.png` (`1728x1080`) — shattered server pylons, glitch bands, and upper-sky lightning leading into the arena.
  - `s08_core_arena/mid.png` (`2688x1080`) — flanking crimson/hot-pink citadel buttresses and low central dais centered on the parked end-clamp viewport.
- **`contact_sheet.png` (`1920x1080`)**:
  - Row 1: all 8 `far.png` chunks left to right in track order (proportional widths).
  - Row 2: all 8 `mid.png` chunks left to right in track order (proportional widths).
  - Row 3: stitched full-track `far` + `mid` composite overview.

## Render time & resources
- Full build (`blender -b --factory-startup -noaudio -P assets/level1/track/_build_farmid/build.py`): **~53 s** wall clock.
- Peak Blender memory during tiled Eevee render: **~168 MB** (well within the 4 GB sandbox budget).
- Output override: set `LEVEL1_OUT=<dir>` to render into an alternate directory.

## Deviations & notes
- Bullet-lane readability (`y 120..600` logical, `180..900` art px) is enforced both by subdued material strengths and a hue-preserving value cap at `0.68` (< 70%), while bright neon emissive trim sits outside the lane (`y > 900`).
