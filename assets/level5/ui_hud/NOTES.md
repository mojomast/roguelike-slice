# Level 5 ui_hud notes — Hive Forge biomech HUD

Bespoke level 5 HUD set replacing the neon level 1 HUD in the Hive Forge
(biomech: honeycomb hex, riveted brass/iron, amber glow, organic cables).

- `hud_frame.png`: 1920x1080 screen overlay. Riveted cast-iron panels with an
  embossed honeycomb and organic cable shading sit at the screen edges only;
  the play area is fully transparent. Brass trim, honey-amber glow accents and
  sickly green signal lights follow the same wire layout as level 1. The score,
  power and lives inset panels stay dark so the HUD text remains readable.
- `hud_power_bar.png`: six empty hex-riveted power cells;
  `hud_power_slot_lit.png` is the matching amber-glowing highlighted slot.
  Slot positions line up with level 1 exactly.
- `hud_life_icon.png`: tiny right-facing biomech hero-ship silhouette for
  spare lives (brass hull, amber cockpit, green spine light).
- `hud_boss_bar_frame.png`: brass-and-cable segmented boss-health frame;
  `hud_boss_bar_fill.png` is the horizontally tileable molten amber fill
  segment (the seam columns are forced identical).

## Layout contract

Sizes, filenames, transparency layout and functional regions are copied
exactly from `assets/level1/ui_hud/`: the build loads each level 1 PNG as a
shape template, copies its alpha channel pixel-for-pixel, and repaints every
visible colour in the Hive Forge palette. Template brightness picks the
material (bright neon wires become brass/amber/bile trim, dim panel plates
become riveted iron); template hue picks the accent family (cyan -> brass,
magenta -> amber, violet -> sickly green, orange -> molten amber, white hot
cores -> honey). Because the alpha channel is copied, the transparent play
area, power-slot positions and boss-bar tiling match level 1 exactly, and the
text areas stay where the HUD draws its text.

## Rebuild

```sh
blender -b --factory-startup -noaudio -P assets/level5/ui_hud/build.py
```

`LEVEL5HUD_OUT` redirects output to another directory. The script is pure
numpy painting with fixed seeds (`"seed": 7150` in the `STYLE` block) — no
scene render, no network, no external assets beyond the committed level 1 HUD
and level 5 background PNGs it reads as templates/backdrop. Two builds are
byte-identical; a full build takes a few seconds.

Tune the look in the single `STYLE` block at the top of `build.py`: palette,
hex radius/strength, rivet spacing, cable shading, grain amplitudes and the
emission brightness threshold that separates glowing trim from plate iron.

`contact_sheet.png` is 1600x900 and shows the frame composited over the level
5 sky/mid background plus every individual piece on labelled plates.
