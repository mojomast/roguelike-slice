# Level 1 assets (neon synthwave)

Kyle picked the neon synthwave audition for level 1; the neon player ship is
the protagonist in every level. Each area folder `assets/level1/<area>/` holds
one headless Blender script plus the PNGs it renders, a contact sheet and
`NOTES.md`.

    blender -b -P assets/level1/<area>/build.py

Every `build.py`:

- puts `assets/level1/_shared` on `sys.path` (relative to `__file__`) and
  imports `level1_assets` (names, sizes, frames: never hard-code them) and
  `neon_style` (the shared look). `STYLE = copy.deepcopy(neon_style.STYLE)`,
  then add area-only keys to that one block.
- has one `build_<asset>()` per asset in a `BUILDERS` dict; `main()` builds
  every row of its area, then `contact_sheet.png`.
- writes to `LEVEL1_OUT` if set, else its own folder.
- renders with Eevee (or Workbench), low samples, transparent film, ortho side
  view facing +X. Strips are equal cells left to right. Backgrounds and beams
  tile horizontally.
- is procedural only: no network, no addons, no external textures. Fonts use
  Blender's built-in font only.

The approved audition `assets/auditions/neon_synthwave/build.py` is the
reference for helpers (materials, wire curves, side camera, glare, tile-edge
fix, numpy compositing); copy what you need into your own build.py.
