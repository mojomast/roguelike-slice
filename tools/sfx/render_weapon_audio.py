#!/usr/bin/env python3
"""Render the committed modular weapon audio set (Program E, EVO-AUD-3).

Calls the EVO-AUD-1 composer (`tools/sfx/weapon_composer.py`) without modifying
it or the recipes, and writes a deterministic runtime set into
`assets/audio/weapons/`:

- every weapon recipe: all twelve layers as variation `v1`, plus `attack` and
  `impact` as `v2` for non-repeating playback selection;
- every modifier recipe: the `accent` layer as `v1` and `v2`.

Each WAV is 16-bit mono 44.1 kHz named `<recipe>__<layer>__v<k>.wav`.
`manifest.json` lists every file with recipe, layer, variation, duration, peak
dBFS, loop flag and composer seed. `README.md` documents the set and how to
re-render it.

CLI:
    python3 tools/sfx/render_weapon_audio.py [--out <dir>] [--recipe-path <file>]
"""
import argparse
import json
import os
import sys
import zlib

HERE = os.path.dirname(os.path.abspath(__file__))
if HERE not in sys.path:
    sys.path.insert(0, HERE)

import weapon_composer as composer

ROOT = os.path.dirname(os.path.dirname(HERE))
DEFAULT_OUT = os.path.join(ROOT, 'assets', 'audio', 'weapons')
DEFAULT_RECIPE_PATH = os.path.join(HERE, 'weapon_recipes.json')

WEAPON_RECIPES = (
    'mirror_engine',
    'solar_lance',
    'graviton_well',
    'chrono_fracture',
)
MODIFIER_RECIPES = (
    'split',
    'ricochet',
    'pierce',
    'chain',
    'homing',
    'returning',
    'perfect_reflect',
)
LAYER_NAMES = tuple(composer.LAYER_NAMES)
SECOND_VARIATION_LAYERS = ('attack', 'impact')
MODIFIER_LAYERS = ('accent',)
VARIATION_LABELS = (1, 2)
LOOP_LAYER = composer.LOOP_LAYER
SIZE_BUDGET_BYTES = 6 * 1024 * 1024

README_TEXT = """# Weapon audio set (Program E)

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
"""


def recipe_seed(recipe_id, recipe):
    if 'seed' in recipe:
        return int(recipe['seed'])
    return zlib.crc32(recipe_id.encode('utf-8')) & 0xffffffff


def build_jobs(cfg):
    recipes = cfg.get('recipes', {})
    if not isinstance(recipes, dict) or not recipes:
        raise ValueError('No recipes in recipe file')
    jobs = []
    for recipe_id in WEAPON_RECIPES:
        if recipe_id not in recipes:
            raise ValueError('Missing weapon recipe: %s' % recipe_id)
        recipe = recipes[recipe_id]
        layers = recipe.get('layers', {})
        missing = [name for name in LAYER_NAMES if name not in layers]
        if missing:
            raise ValueError('Recipe %s is missing layers: %s' % (recipe_id, ', '.join(missing)))
        for layer_name in LAYER_NAMES:
            jobs.append((recipe_id, layer_name, VARIATION_LABELS[0]))
            if layer_name in SECOND_VARIATION_LAYERS:
                jobs.append((recipe_id, layer_name, VARIATION_LABELS[1]))
    for recipe_id in MODIFIER_RECIPES:
        if recipe_id not in recipes:
            raise ValueError('Missing modifier recipe: %s' % recipe_id)
        layers = recipes[recipe_id].get('layers', {})
        for layer_name in MODIFIER_LAYERS:
            if layer_name not in layers:
                raise ValueError('Recipe %s is missing layer: %s' % (recipe_id, layer_name))
            for variation in VARIATION_LABELS:
                jobs.append((recipe_id, layer_name, variation))
    return jobs


def render_set(out_dir, recipe_path=None):
    if recipe_path is None:
        recipe_path = DEFAULT_RECIPE_PATH
    cfg = composer.load_recipes(recipe_path)
    recipes = cfg.get('recipes', {})
    jobs = build_jobs(cfg)
    peak_limit = float(cfg.get('peak_dbfs', -1.0))
    os.makedirs(out_dir, exist_ok=True)

    files = []
    recipe_seeds = {}
    for recipe_id, layer_name, variation in jobs:
        recipe = recipes[recipe_id]
        seed = recipe_seed(recipe_id, recipe)
        recipe_seeds[recipe_id] = seed
        params = composer.merge_layer(recipe, layer_name, cfg.get('defaults'))
        pcm, stats = composer.render_layer(layer_name, params, seed, variation - 1, cfg)
        filename = '%s__%s__v%d.wav' % (recipe_id, layer_name, variation)
        composer.write_wav(os.path.join(out_dir, filename), pcm)
        files.append({
            'file': filename,
            'recipe': recipe_id,
            'kind': str(recipe.get('kind', 'weapon')),
            'layer': layer_name,
            'variation': variation,
            'seed': seed,
            'duration': stats['duration'],
            'peak_dbfs': stats['peak_dbfs'],
            'rms': stats['rms'],
            'rms_dbfs': stats['rms_dbfs'],
            'loop': bool(stats['loop']),
        })

    manifest = {
        'version': 1,
        'generator': 'tools/sfx/render_weapon_audio.py',
        'composer': 'tools/sfx/weapon_composer.py',
        'recipes_file': 'tools/sfx/weapon_recipes.json',
        'sample_rate': composer.SR,
        'bit_depth': 16,
        'channels': 1,
        'peak_dbfs_limit': peak_limit,
        'size_budget_bytes': SIZE_BUDGET_BYTES,
        'composer_seeds': recipe_seeds,
        'files': files,
    }
    manifest_path = os.path.join(out_dir, 'manifest.json')
    with open(manifest_path, 'w', encoding='utf-8', newline='\n') as handle:
        json.dump(manifest, handle, indent=2, sort_keys=True)
        handle.write('\n')

    readme_path = os.path.join(out_dir, 'README.md')
    with open(readme_path, 'w', encoding='utf-8', newline='\n') as handle:
        handle.write(README_TEXT)

    return manifest


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument('--out', default=DEFAULT_OUT, help='output folder for WAV files, manifest.json and README.md')
    parser.add_argument('--recipe-path', dest='recipe_path', default=None, help='path to weapon_recipes.json')
    args = parser.parse_args(argv)
    try:
        manifest = render_set(args.out, recipe_path=args.recipe_path)
    except ValueError as exc:
        sys.exit(str(exc))
    total = sum(os.path.getsize(os.path.join(args.out, entry['file'])) for entry in manifest['files'])
    print('%d wav files, %.2f MB -> %s' % (len(manifest['files']), total / (1024.0 * 1024.0), args.out))


if __name__ == '__main__':
    main()
