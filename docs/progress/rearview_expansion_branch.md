# Rearview expansion: branch scenery

Four `assets/rearview/*_branch` builders use `_fork_studio.py` to generate relief maps, then render emission cards in Cycles from -Y. Each folder includes its own NOTES, two enclosed flight frames, an enclosed vista, an open vista, a transparent open pass, a twin-opening gate and a six-panel review sheet. Set `REARVIEW_OUT` per build for an isolated output folder.

| Level | Enclosed | Open |
| --- | --- | --- |
| Iron Lattice | Armored diamond lock | Orbital drydock |
| Crimson Vein | Contractile valve | Clot Fields |
| Cel Shock | Skewed ink panels | Balloon Sky above Comic City |
| Hive Forge | Ribbed Piston Heart | Neural Spire |

Blender 4.3.2 rendered all 28 PNGs. Visually inspected the four sheets. Independent pixel checks passed: expected RGBA sizes, fully opaque sheets and vistas, transparent ring edges and 304-square flight centres, sparse parallax with clear centres, transparent 128-square patches at both route centres and a continuous opaque 24-pixel divider strip.

First pass: square card geometry vertically cropped the 16:9 sheets. Corrected the card aspect ratio, clamped the valve's signed radius before fractional fog attenuation, and inset Hive Forge's outer teeth. The coordinating session owns the `tests/assets/test_rearview_<level>_branch.py` contract tests and integration.
