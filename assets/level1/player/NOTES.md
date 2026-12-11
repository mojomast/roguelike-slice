# Level 1 player notes

- `player_ship.png`: neutral 128x64 gameplay sprite; nose-right, dark translucent hull, cyan rim, magenta panel accents, canopy, twin nacelles and violet running lights.
- `player_ship_hero.png`: the same procedural ship at menu resolution with a finer line scale, violet halo and stronger bloom.
- `player_ship_bank_up.png` / `player_ship_bank_down.png`: slight then full foreshortened bank; up exposes a cyan upper lip, down exposes a magenta belly lip.
- `player_ship_thrust.png`: four equal cells of twin-nacelle flame length: short, long, flicker, long.
- `player_ship_damage.png`: white hit flash, cracked hull with sparks, then critical orange flicker with smoke wisps.
- `player_ship_n.png`: procedural normal map matching the neutral silhouette, with canopy and spine relief.
- Palette, emission strengths, glow, ship scale, strip spacing, roll angles and contact-sheet layout are tuned in the single `STYLE` extension block near the top of `build.py`.
- Hull outlines and plate shapes are the constants directly above `add_ship`; edit those silhouettes rather than scattering dimensions through builders.
- Rebuild from the repo root with `blender -b -P assets/level1/player/build.py`; set `LEVEL1_OUT` to redirect output.
- Render time is about 22 seconds for the whole area using Eevee at four samples.
