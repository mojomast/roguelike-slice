# VFX-03 progress: glow, renderer profiles and level tints

## Done

- Extended `src/vfx/vfx_tint_profile.gd` (`VfxTintProfile`) with:
  - `@export var color_roles: Dictionary = {}` mapping named colour roles (e.g. `&"explosion"` or `"explosion"`) to `Color` values per level tint without duplicating `VfxDef` resources. The default empty dictionary preserves existing behaviour.
  - Pure helper `resolve_color(role: StringName, base: Color) -> Color` returning the remapped colour when `role` is present in `color_roles` (supporting both `StringName` and `String` keys, plus valid HTML colour strings) and falling back to `base` when `role` is empty, unmapped, or `color_roles` is empty.
  - Null-safe static convenience helper `resolve_color_for(profile: VfxTintProfile, role: StringName, base: Color) -> Color` for call sites reading `VfxBus.tint`.
- Added `tests/vfx/test_vfx_tint_roles.gd` (and its Godot-generated `.uid`) with the two named contract tests:
  - `test_tint_remaps_named_color_roles`
  - `test_empty_remap_keeps_base_color`

## One-line hookup for call sites outside this ticket

`VfxBlock`, `VfxPool`, `VfxInstance`, and `data/vfx/defs/*.tres` are outside the files assigned to VFX-03. To apply role remaps at runtime when a `VfxDef` or `VfxBlockDef` tags a colour with a `color_role` param:

```gdscript
var color := VfxTintProfile.resolve_color_for(VfxBus.tint, StringName(p("color_role", "")), base)
```

Or inside `VfxPool` / `VfxInstance` when forwarding a resolved role colour in `opts`:

```gdscript
var color := VfxTintProfile.resolve_color_for(VfxBus.tint, role, base)
```

## Test results

- `timeout 600 tools/run_tests.sh -gselect=test_vfx_tint_roles.gd`
  - 1 script, 2/2 tests passed, 10 asserts (0.447s).
- `timeout 900 tools/run_tests.sh`
  - 73 scripts, 298 tests, 298 passing, 3150 asserts (72.16s), all tests passed.

## Left / assumptions

- Wiring `resolve_color_for(...)` into `VfxBlock` / `VfxPool` and adding `color_role` tags to `data/vfx/defs/*.tres` or level tint `.tres` files belongs to a follow-up ticket that owns those files.
- Untracked `.png.import` files recreated under `assets/level1/` during Godot's `--import` pass were removed so only the assigned files appear in the diff.
