# Weapon audio set (Program E)

Committed runtime set rendered offline from `tools/sfx/weapon_recipes.json` by
the EVO-AUD-1 composer (`tools/sfx/weapon_composer.py`).

- Weapons (`mirror_engine`, `solar_lance`, `graviton_well`, `chrono_fracture`):
  all twelve layers as `v1`, plus `attack` and `impact` as `v2` so the runtime
  can select non-repeating variations.
- Modifiers (`split`, `ricochet`, `pierce`, `chain`, `homing`, `returning`,
  `perfect_reflect`): the `accent` layer as `v1` and `v2`.

Every file is 16-bit mono 44.1 kHz WAV named `<recipe>__<layer>__v<k>.wav`.
`manifest.json` lists every file with its recipe, layer, variation, duration,
peak dBFS, loop flag (`charge_sustain` loops) and composer seed.

## Re-render

    python3 tools/sfx/render_weapon_audio.py

The render is deterministic (byte-identical) and uses only the Python standard
library. Do not commit Godot `.import` files for this folder.
