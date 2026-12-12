# Level 1 extras (neon synthwave)

## Rendered assets
- `enemy_sniper.png` (96x48, RGBA 8-bit): side-view sniper craft facing +X with a dark indigo swept-wing chassis, top targeting scope pod, magenta outer rim, cyan trim, and a long glowing cyan/white accelerator barrel ringed with magenta coils.
- `boss_gatekeeper.png` (384x256, RGBA 8-bit): gate-shaped mid-boss facing +X with two armored dark indigo gate pods (top and bottom) edged in cyan and magenta, a recessed central core slit glowing magenta/white-hot, and cyan containment bars across the gate channel. Matches `boss_mid.png`'s world scale and neon synthwave shading while keeping a distinct C-shaped gate silhouette.
- `contact_sheet.png` (1600x900, RGBA 8-bit): scaled preview of both assets over the neon synthwave grid backdrop.

## Render setup & timing
- Rebuild from the repo root with `blender -b --factory-startup -noaudio -P assets/level1/extras/build.py` (set `LEVEL1_OUT` to redirect output).
- Engine: `BLENDER_EEVEE_NEXT`, 4 TAA samples, ortho side camera, transparent film, `FOG_GLOW` compositor glare.
- Total render time: ~33 seconds headless on Blender 4.5.17 LTS (`enemy_sniper` ~22.5s cold shader compile, `boss_gatekeeper` ~9.0s, plus contact sheet compositing).

## Deviations & notes
- Imports `neon_style.STYLE` and `level1_assets` helpers from `assets/level1/_shared` without modifying shared files; the two extras asset entries live in `ASSETS` inside `assets/level1/extras/build.py`.
- All geometry is deterministic procedural Blender meshes and bevelled 3D curves (no external textures, addons, or network).
- Glare compositor parameters handle both Blender 4.5 socket inputs (`Threshold`, `Size`, `Mix`) and attribute fallbacks.
