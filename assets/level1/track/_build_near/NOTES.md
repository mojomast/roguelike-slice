# Level 1 Track — `near` Layer (scroll factor 0.75, TRK-NEAR / TRK-NEON)

## Neon revision pass (TRK-NEON)

- Replaced all rust/brown industrial silhouettes and wires in `s03`–`s05` (and dim orange-brown cables in `s01`–`s02`) with deep night indigo/near-black metal silhouettes (`(0.010, 0.005, 0.028)` / `(0.005, 0.003, 0.016)`) and bright neon violet, hot magenta, and electric cyan emissive rims, louvers, trusses, and coolant pipes.
- Retained warm furnace amber exclusively for the small circular smokestack warning beacons in `s04_foundry_stacks`.
- All 8 `near.png` chunks now have `0.0%` brown pixels, and `s03`–`s05` carry `6.9%–8.2%` bright magenta/cyan pixels (`24%–27%` of non-transparent pixels).

## What was rendered

One continuous procedural Blender 4.5 panorama (`19104 x 1080` art px, `199.0 x 11.25` world units at `96 art px = 1.0 world unit`) covering all 8 segments of `data/levels/tracks/level_1_track.tres`, sliced directly into the 8 `near.png` STRIP chunks so every adjacent pair shares **192 pixel-identical art pixels** (`2M`, where `M = 64` logical px = `96` art px):

| Segment | Biome | Art Size | Panorama X Range (art px) | Visual Highlights |
|---|---|---|---|---|
| `s01_neon_gate/near.png` | neon city | `2496x1080` | `[-96, 2400)` | LVL-1 neon highway rails, diamond cross-braces, tapered violet pylons, slung neon cables, and the Neon Gate archway lintel. |
| `s02_neon_boulevard/near.png` | neon city | `2496x1080` | `[2208, 4704)` | Continues neon highway deck with boulevard parapets, holo-sign frames, and neon gusset transition approaching the foundry. |
| `s03_foundry_intake/near.png` | industrial | `2496x1080` | `[4512, 7008)` | Dark indigo metal floor girders, intake louver ducts, magenta/cyan neon trim, and overhead foundry rafters ramping in from the top. |
| `s04_foundry_stacks/near.png` | industrial | `2496x1080` | `[6816, 9312)` | Tapered dark-metal smokestack manifolds with magenta/cyan trim, amber beacon glints, floor trusses, and overhead crane girders. |
| `s05_coolant_trench/near.png` | industrial | `2496x1080` | `[9120, 11616)` | Tighter upper and lower dark insulated coolant pipelines with flange collars and bright electric cyan indicator lines. |
| `s06_storm_front/near.png` | data storm | `2496x1080` | `[11424, 13920)` | Overhead trench terminates early to open the sky; wet-slate data conduit deck with tilted relay pylons and data-green fiber lines. |
| `s07_storm_eye/near.png` | data storm | `2496x1080` | `[13728, 16224)` | Open-sky sleek slate girders, tall slender sensor masts, suspended data cable, transitioning to wine-maroon armor plates. |
| `s08_core_arena/near.png` | boss arena | `2976x1080` | `[16032, 19008)` | Widened last-segment chunk (`+480` px) with symmetrical wine-maroon/hot-pink Core Arena buttresses and corner crown trusses centered on the parked boss camera (`x = 187.0` world units, distance `15104`). |

Also generated `contact_sheet.png` (`1920x1080`): full stitched panorama strip across the top, followed by 2x4 framed thumbnails of `s01` through `s08` in track order left-to-right.

## Render setup & timing

- Engine: `BLENDER_EEVEE_NEXT`, 2 TAA samples, orthographic side camera, transparent film, `FOG_GLOW` compositor glare (`LOW` quality, `mix = -0.24`, `threshold = 0.55`).
- Tiled rendering: 8 horizontal tiles of `2388` core px + `192` px glare bleed on each side (`2772x1080` per render), cropped and stitched in `numpy` (`uint8`, ~82 MB panorama buffer; peak Blender RAM ~142 MB).
- Total render time: **~38.2 seconds** headless (`blender -b --factory-startup -noaudio -P assets/level1/track/_build_near/build.py`).
- Deterministic: all procedural variation uses a fixed trigonometric hash (`det_hash`) with constant seeds.

## Bullet-lane readability & deviations

- The bullet lane (`y_logical = 120..600`, `y_art = 180..900`) remains predominantly transparent across all 8 chunks so pink/magenta enemy bullets and cyan player shots stay crisp.
- Industrial palette updated per TRK-NEON to dark indigo metal with neon magenta/cyan emissive trim.
