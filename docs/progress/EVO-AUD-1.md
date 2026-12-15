# EVO-AUD-1 progress

## Done

- Added `tools/sfx/weapon_recipes.json` with editable, data-driven recipes:
  - weapons: `mirror_engine`, `solar_lance`, `graviton_well`, `chrono_fracture`
  - modifier accents: `split`, `ricochet`, `pierce`, `chain`, `homing`, `returning`, `perfect_reflect`
  - every recipe defines all twelve layers: `attack`, `body`, `element`, `accent`,
    `charge_start`, `charge_sustain`, `charge_threshold`, `release`, `impact`,
    `tail`, `reflect`, `overload`
  - layer data covers voice choice (`osc`/`noise`/`fm`/`bell`), oscillator shape,
    pitch sweep, envelopes (exp/adsr/swell/flat), filters, saturation, reverse,
    feedback echo, LFO, duration, gain and partials.
- Added `tools/sfx/weapon_composer.py`:
  - CLI: `--out <dir> [--recipe id] [--variations n]` (default 4 variations)
  - writes 16-bit mono 44.1 kHz WAVs named `<recipe>__<layer>__v<k>.wav`
  - writes deterministic `manifest.json` with per-file peak dBFS, RMS, duration
    and loop flags
  - per-layer peak normalisation to -1 dBFS, 2 ms first/last edge ramps on
    one-shots, crossfaded seamless loop for `charge_sustain`
  - per-recipe/per-layer/per-variation seeded RNG (micro-pitch, envelope and
    transient jitter, different noise realisations) so output is byte-identical
    across runs while variations differ.
- Added `tools/sfx/test_weapon_composer.py` with the four required tests:
  `test_every_recipe_has_all_twelve_layers`,
  `test_render_is_deterministic_and_unclipped`,
  `test_variations_differ_but_share_identity`,
  `test_sustain_loop_is_seamless`.

## Test results

Run:

```
timeout 900 python3 -m unittest tools/sfx/test_weapon_composer.py -v
```

Observed: all 4 tests pass (`Ran 4 tests in 13.441s`, `OK`). The test class
renders all 11 recipes x 12 layers x 4 variations into a temporary directory
and checks byte-identical repeat renders, WAV format/peak limits, per-layer
manifest data, variation difference with spectral/RMS identity, and loop
boundary continuity.

Also checked the CLI with `--recipe solar_lance --variations 2`, which wrote
24 WAVs plus `manifest.json`.

## Assumptions

- The sandbox `python3` has no `numpy` or `scipy`, so `tools/sfx/dsp.py` cannot
  be imported here. `weapon_composer.py` uses only the Python standard library
  and mirrors the `dsp.py` primitives (oscillator shapes, FM, additive bell,
  coloured noise, envelopes, filters, tanh drive, feedback delay, normalisation)
  deterministically and cross-platform. No new dependencies were added.
- `charge_sustain` is always treated as the seamless loop layer; the other
  layers are one-shots with 2 ms edge ramps.
- No assets under `assets/` were written or modified; rendering/wiring into the
  game mix is left for the follow-up WIRE ticket.
- Only the assigned new files (plus this progress note) were added; no existing
  file was edited.
