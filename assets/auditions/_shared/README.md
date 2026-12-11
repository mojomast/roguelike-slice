# Blender style auditions

Each style folder `assets/auditions/<style>/` holds one headless Blender
script, `build.py`, plus the PNGs it renders and a short `STYLE.md`.

    blender -b -P assets/auditions/<style>/build.py

Rules every `build.py` follows:

- Import the shared table: add `assets/auditions/_shared` to `sys.path`
  (relative to `__file__`) and `import asset_list`. File names and pixel sizes
  come only from `asset_list.ASSETS`; never hard-code them.
- One `STYLE = {...}` config block at the top: palette, materials, shading,
  outline, render engine and samples, render resolution scale, camera.
- One builder function per asset, `build_<asset_name>()`, registered in a
  `BUILDERS` dict keyed by asset name. A new asset is one table row plus one
  function; a new style is a copy of a folder with a new `STYLE` block.
- Orthographic side view, subject facing right (+X), transparent film (PNG
  RGBA). Backgrounds are 1920x1080 and tile horizontally: the left and right
  edge columns must match.
- Output goes next to `build.py` unless `AUDITION_OUT` is set.
- Light renders only: Eevee or Workbench, low samples. No network, no addons,
  no external textures; everything is procedural.

`assets/auditions/.gdignore` keeps Godot from importing these files until a
style is picked and promoted into the game's asset folders.
