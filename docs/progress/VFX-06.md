# VFX-06 Progress Note

## Summary of Changes

Completed the remaining items for ticket **VFX-06** (Beam core block with beam, orb and plasma shaders):

1. **Beam modes in `beam_core.gdshader` and `src/vfx/blocks/beam_core_block.gd`**
   - Added `pulse_speed`, `pulse_freq`, `pulse_depth`, `charge_progress`, and `charge_glow` uniforms to `assets/vfx/shaders/beam_core.gdshader`, all defaulting to `0.0` so existing materials (`beam_laser.tres`, `beam_rail.tres`, `beam_enemy.tres`, `beam_warning.tres`) render identically.
   - Added `@export var mode: String = MODE_CONTINUOUS` and `mode` param support (`"continuous"`, `"pulse"`, `"wavy"`, `"charge"`) to `BeamCoreBlock`, plus data-driven mode/default constants at the top of the file.
   - Extended `KNOWN_PARAMS` with `mode`, `pulse_speed`, `pulse_freq`, `pulse_depth`, `wave_amp`, `wave_freq`, `wave_speed`, `charge_time`, and `charge_glow`.
   - Supported runtime updates via `set_param` for `&"length"`, `&"width"`, `&"mode"`, and `&"charge_progress"`, immediately applying shader uniforms and beam scale.
   - Preserved existing continuous, instant/rail afterimage, and stop fade behaviour when `mode` is omitted.

2. **Boss plasma shader and material**
   - Created `assets/vfx/shaders/plasma.gdshader` using the shared shader includes (`lib/blend.gdshaderinc`, `lib/noise.gdshaderinc`, `lib/uv_fx.gdshaderinc`, `lib/vfx_common.gdshaderinc`) with domain-warped fbm plasma filaments, hot white core, pulse modulation, and `length_px` compatibility with `BeamCoreBlock`.
   - Created `assets/vfx/materials/beam_plasma.tres` referencing `plasma.gdshader`.
   - Generated and kept `assets/vfx/shaders/plasma.gdshader.uid`.

3. **GUT tests (`tests/vfx/test_beam_core.gd`)**
   - `test_beam_length_param_updates`: verifies `set_param(&"length", ...)` updates `BeamCoreBlock.scale.x` and `length_px` shader uniform (including clamping non-positive lengths to `1.0`).
   - `test_instant_beam_fades_out`: verifies instant beam holds at full alpha/width, collapses toward `afterimage_width` while fading, finishes after `hold + fade`, and releases cleanly via `VfxBus` (`rail_shot`).
   - `test_beam_modes_set_shader_uniforms`: verifies `continuous`, `pulse`, `wavy`, and `charge` modes set and clear the expected shader uniforms, `charge_progress` ramps over `charge_time`, runtime mode switching clears previous mode uniforms, and `beam_plasma.tres` compiles and exposes uniforms.
   - Generated and kept `tests/vfx/test_beam_core.gd.uid`.

## Test Results

- Targeted test run (`timeout 600 tools/run_tests.sh -gselect=test_beam_core.gd`):
  - **1 script, 3/3 tests passed, 41 asserts, 0 failures.**
- Full test suite (`timeout 900 tools/run_tests.sh`):
  - **73 scripts, 299/299 tests passed, 3184 asserts, 0 failures (100.083s).**

## What Is Left / Follow-ups

- **Boss beam VfxDef wiring (follow-up ticket):** `data/vfx/defs/boss_beam.tres` is outside this ticket's file lease. A follow-up ticket owning `data/vfx/defs/` should swap `boss_beam.tres` (or add a dedicated boss plasma beam `VfxDef`) to use `res://assets/vfx/materials/beam_plasma.tres`, and optionally add `VfxDef` presets exercising the `pulse`, `wavy`, and `charge` modes of `beam_core`.

## Assumptions & Notes

- No new sprite/art keys or image files were added under `assets/`; `tests/levels/test_level_one_art.gd` and `tests/skins/test_asset_contract.gd` remain green.
- `BeamCoreBlock` defaults to `MODE_CONTINUOUS` and preserves base material `wave_*` values when not in `MODE_WAVY`, ensuring zero visual regression for existing beam `VfxDef` resources.
