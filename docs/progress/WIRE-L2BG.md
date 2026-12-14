# WIRE-L2BG: level 2 normal parallax wired to Iron Lattice art

## Done

- Replaced the three generic `backgrounds` sub-resources in
  `data/levels/level_2.tres` with four bespoke layers, mirroring level 1's
  sky/far/mid/near structure:
  - `bg_l2a_sky` — placeholder `bg_layer_0`, speed 8.0, tint `Color(1,1,1,1)`
  - `bg_l2a_far` — placeholder `bg_layer_1`, speed 18.0, tint `Color(1,1,1,1)`
  - `bg_l2a_mid` — placeholder `bg_layer_2`, speed 34.0, tint `Color(1,1,1,1)`
  - `bg_l2a_near` — no placeholder (defaults to `bg_layer_0`, like level 1's
    near layer), speed 62.0, tint `Color(1,1,1,0.95)`
- Removed the replaced `Resource_bg_far/mid/near` sub-resources; new ids are
  `Resource_bg_sky/far/mid/near`.
- `boss_backgrounds` (`bg_l2b_far/mid/near`), `music`, `stage`, `art`,
  `palette`, `vfx_tint`, `track` and every other field are unchanged.
- Added `tests/levels/test_level2_backgrounds_wired.gd` with the four required
  test functions. Keys resolve through `level.art.lookup()` (the level's
  `hardsurface_pixel` art set) to the real 1920x1080
  `assets/level2/backgrounds/bg_l2a_*.png` textures. No key-map change was
  needed because the key names match the file stems and the art set searches
  `assets/level2` recursively.

## Tests run (headless, `tools/run_tests.sh -gselect=<file>`)

| File | Tests | Passing | Asserts |
|---|---|---|---|
| `tests/levels/test_level2_backgrounds_wired.gd` | 4 | 4 | 49 |
| `tests/levels/test_level_2.gd` | 4 | 4 | 139 |
| `tests/levels/test_level2_boss_backdrop.gd` | 2 | 2 | 44 |
| `tests/levels/test_background_layer_def.gd` | 2 | 2 | 289 |

All passed. `test_level_2.gd` still passes unchanged: the `bg_layer_0/1/2`
keys remain present as placeholders, and the near layer's default placeholder
keeps `test_background_layer_def.gd`'s non-empty-placeholder check satisfied.

No existing test was edited, skipped or weakened.

## Assumptions / notes

- Tints start near white as specified; only the near layer uses alpha 0.95.
  They may need a small adjustment after a visual pass, but the art is already
  palette-matched.
- `bg_l2a_near` omits an explicit `placeholder`, matching level 1's `_near`
  layers; `BackgroundLayerDef.placeholder` therefore stays at its default
  `bg_layer_0`.
- The first Godot import pass generated hundreds of untracked `*.import` files
  and a few unrelated `*.uid` files for existing assets. They were removed
  again so the working tree carries only this ticket's files; they regenerate
  on the next import. The `.uid` for the new test file is kept.

## Left

- Nothing code-wise. GitHub CI (ubuntu/windows) is the full-suite gate per the
  velocity test rule.
