# Level 1 ui_font notes

- `font_score.png` is the 768x256 score glyph sheet: 48x64 cells, 16 columns,
  in the exact `level1_assets` character order. It uses cyan emissive built-in
  font geometry over a small magenta neon offset.
- `font_multiplier.png` is the 576x96 Balatro-style multiplier sheet: 48x96
  cells, 12 columns, larger orange emissive glyphs with a magenta glow offset.
- Each `<name>_map.json` records `cell`, `cols`, and `chars` for runtime lookup.
- Glyphs use only Blender's built-in font, extruded and bevelled procedurally;
  there are no font files, textures, addons, or external inputs.
- Tune colors in the shared `neon_style.STYLE` palette. Area-only sizing,
  baseline, shadow, extrusion, and glow strength live in the `STYLE["font"]`
  block at the top of `build.py`.
- `width_fill`, `height_fill`, and `vertical_stretch` control cell fill;
  `bottom_margin` controls the shared baseline position within every row.
- `contact_sheet.png` is a dark neon review layout composited with numpy.
- Full render time is about 6 seconds with Eevee at 4 samples on this machine.
