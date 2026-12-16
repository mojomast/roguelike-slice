#!/usr/bin/env python3
"""Render the committed modular weapon audio set (WI-AUDIO-PROD, Program E).

Calls the offline composer (`tools/sfx/weapon_composer.py`) and writes a
deterministic runtime set into `assets/audio/weapons/`:

- every archetype recipe (`archetypes` in weapon_recipes.json): all 14 layers
  as `v1`, plus the bounded second-variation layers as `v2`;
- every modifier recipe (`kind == "modifier"`): its `accent` layer as `v1`/`v2`,
  including the legacy `split/ricochet/pierce/chain/homing/returning/
  perfect_reflect` stable filenames;
- every element recipe (`kind == "element"`): `element` and `accent` as
  `v1`/`v2`.

Each WAV is 16-bit mono 44.1 kHz named `<recipe>__<layer>__v<k>.wav` with
1-based variation labels. `manifest.json` lists every file with recipe, layer,
variation, duration, loudness, peak, loop flag, composer seed and the declarative
archetype/element/accent/evolution/synergy/Overdrive maps. `README.md`
documents the set and how to re-render it.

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

LAYER_NAMES = tuple(composer.LAYER_NAMES)
LOOP_LAYER = composer.LOOP_LAYER
VARIATION_LABELS = (1, 2)
SIZE_BUDGET_BYTES = 12 * 1024 * 1024


def recipe_seed(recipe_id, recipe):
    if 'seed' in recipe:
        return int(recipe['seed'])
    return zlib.crc32(recipe_id.encode('utf-8')) & 0xffffffff


def _require_layers(recipe_id, recipe, required):
    layers = recipe.get('layers')
    if not isinstance(layers, dict):
        raise ValueError('Recipe %s has no layers' % recipe_id)
    missing = [name for name in required if name not in layers]
    if missing:
        raise ValueError('Recipe %s is missing layers: %s' % (recipe_id, ', '.join(missing)))


def build_jobs(cfg):
    recipes = cfg.get('recipes', {})
    if not isinstance(recipes, dict) or not recipes:
        raise ValueError('No recipes in recipe file')
    archetypes = list(cfg.get('archetypes', []))
    if not archetypes:
        raise ValueError('Recipe file has no archetypes list')
    contract = cfg.get('variation_contract', {})
    v2_layers = list(contract.get('archetype_v2_layers', []))
    modifier_vars = list(contract.get('modifier_variations', VARIATION_LABELS))
    element_layers = list(contract.get('element_layers', ['element', 'accent']))
    element_vars = list(contract.get('element_variations', VARIATION_LABELS))
    for variation in v2_layers:
        if variation not in LAYER_NAMES:
            raise ValueError('Unknown v2 layer: %s' % variation)

    jobs = []
    seen = set()

    def add(recipe_id, layer, variation):
        key = (recipe_id, layer, variation)
        if key in seen:
            raise ValueError('Duplicate render job: %s %s v%d' % key)
        seen.add(key)
        jobs.append(key)

    for recipe_id in archetypes:
        if recipe_id not in recipes:
            raise ValueError('Missing archetype recipe: %s' % recipe_id)
        recipe = recipes[recipe_id]
        if str(recipe.get('kind')) != 'weapon':
            raise ValueError('Archetype %s is not kind weapon' % recipe_id)
        _require_layers(recipe_id, recipe, LAYER_NAMES)
        for layer_name in LAYER_NAMES:
            add(recipe_id, layer_name, VARIATION_LABELS[0])
            if layer_name in v2_layers:
                add(recipe_id, layer_name, VARIATION_LABELS[1])
    for layer_name in v2_layers:
        if layer_name == LOOP_LAYER:
            raise ValueError('Loop layer cannot be rendered as a second variation')

    for recipe_id in sorted(recipes):
        if str(recipes[recipe_id].get('kind', 'weapon')) != 'modifier':
            continue
        _require_layers(recipe_id, recipes[recipe_id], ('accent',))
        for variation in modifier_vars:
            add(recipe_id, 'accent', int(variation))

    for recipe_id in sorted(recipes):
        if str(recipes[recipe_id].get('kind', 'weapon')) != 'element':
            continue
        _require_layers(recipe_id, recipes[recipe_id], element_layers)
        for layer_name in element_layers:
            for variation in element_vars:
                add(recipe_id, layer_name, int(variation))

    accent_map = cfg.get('accent_recipes', {})
    for key, target in accent_map.items():
        recipe_id = target.get('recipe')
        layer_name = target.get('layer', 'accent')
        if recipe_id not in recipes:
            raise ValueError('Accent %s targets missing recipe %s' % (key, recipe_id))
        if layer_name not in recipes[recipe_id].get('layers', {}):
            raise ValueError('Accent %s targets missing layer %s:%s' % (key, recipe_id, layer_name))
    for key, target in cfg.get('element_recipes', {}).items():
        recipe_id = target.get('recipe')
        layer_name = target.get('layer', 'element')
        if recipe_id not in recipes:
            raise ValueError('Element %s targets missing recipe %s' % (key, recipe_id))
        if layer_name not in recipes[recipe_id].get('layers', {}):
            raise ValueError('Element %s targets missing layer %s:%s' % (key, recipe_id, layer_name))
    return jobs


def build_readme(cfg, manifest):
    archetypes = list(cfg.get('archetypes', []))
    accent_map = cfg.get('accent_recipes', {})
    element_map = cfg.get('element_recipes', {})
    loud = cfg.get('loudness', {})
    targets = loud.get('targets', {})
    finales = sorted(cfg.get('overdrive_finales', {}).keys())
    lines = [
        '# Weapon audio set (Program E / WI-AUDIO-PROD)',
        '',
        'Committed runtime set rendered offline from `tools/sfx/weapon_recipes.json`',
        'by `tools/sfx/weapon_composer.py` and `tools/sfx/render_weapon_audio.py`.',
        'Every file is 16-bit mono 44.1 kHz WAV named `<recipe>__<layer>__v<k>.wav`',
        'with 1-based variation labels (`v1`, `v2`). `charge_sustain` is the only',
        'looping layer; all other layers are one-shots with edge fades.',
        '',
        '## Contents',
        '',
        '- %d WAV files, `manifest.json` and this `README.md` (%d recipes total).' % (
            len(manifest['files']), len(cfg.get('recipes', {}))),
        '- %d archetype recipes: `%s`.' % (len(archetypes), '`, `'.join(archetypes)),
        '  All 14 layers render as `v1`; `attack`, `impact`, `accent`,',
        '  `charge_start`, `charge_threshold`, `release`, `reflect`, `overload`,',
        '  `evolution` and `synergy` also render as `v2` (bounded variation).',
        '- %d modifier accent recipes (`kind: modifier`), each rendering `accent` v1/v2.' % sum(
            1 for r in cfg.get('recipes', {}).values() if r.get('kind') == 'modifier'),
        '- %d element recipes (`kind: element`), each rendering `element` and `accent` v1/v2.' % sum(
            1 for r in cfg.get('recipes', {}).values() if r.get('kind') == 'element'),
        '- Map `archetype_<id>` resolves to recipe `<id>` through `aliases` in the manifest',
        '  and recipes file (preserving the stable filenames of the original four',
        '  archetypes and seven legacy modifier recipes).',
        '',
        '## Declarative cue maps',
        '',
        '- Elements (%d): %s.' % (len(element_map), ', '.join(
            '`%s` -> `%s:%s`' % (k, v['recipe'], v['layer']) for k, v in sorted(element_map.items()))),
        '- Modifier `audio_accent` keys (%d): %s.' % (len(accent_map), ', '.join(
            '`%s` -> `%s:%s`' % (k, v['recipe'], v['layer']) for k, v in sorted(accent_map.items()))),
        '- Overdrive finales (%d): %s (recipe `release` v1).' % (len(finales), ', '.join('`%s`' % f for f in finales)),
        '- Evolution cues (%d) and synergy cues (%d) are mapped in `manifest.json` to' % (
            len(cfg.get('evolution_cues', {})), len(cfg.get('synergy_cues', {}))),
        '  archetype `evolution`/`synergy` v1/v2 layers.',
        '- Cue layers: fire = `attack` + `body` + `element` + `accent` + `tail`;',
        '  charge stages = `charge_start` (stage 1), `charge_sustain` loop (stage 2),',
        '  `charge_threshold` (stage 3); release = `release`; perfect/overheld adds',
        '  `overload`; reflection = `reflect`.',
        '',
        '## Loudness and headroom',
        '',
        '- Metric: `%s` (loudest %.0f ms window RMS, unweighted); per-file' % (
            loud.get('metric', 'loudest_30ms_rms_dbfs'), float(loud.get('window_s', 0.03)) * 1000.0),
        '  tolerance +/-%.1f dB; peak ceiling %.1f dBFS; optional per-layer' % (
            float(loud.get('tolerance_db', 1.5)), float(loud.get('peak_dbfs', -1.0))),
        '  `target_loudness_dbfs` (or legacy `target_rms_dbfs`) overrides the editable table.',
        '- Sustain loops (`charge_sustain`) must stay within +/-%.1f dB of the' % float(
            loud.get('sustain_balance_tolerance_db', 1.5)),
        '  attack/body loudness targets; the limiter release is %.0f ms.' % float(
            loud.get('limiter_release_ms', 40.0)),
        '- Targets (dBFS): %s.' % ', '.join(
            '`%s` %.1f' % (k, float(targets[k])) for k in LAYER_NAMES if k in targets),
        '- Manifest entries record `peak_dbfs`, overall `rms_dbfs`, `loudness_dbfs`,',
        '  `target_loudness_dbfs`, `loudness_error_db`, `limiter_reduction_db` and `loop`.',
        '',
        '## Import policy',
        '',
        'The offline renderer never writes Godot `.import` sidecars. Import metadata',
        'is generated by the parent/runtime integration import pass; do not hand-edit',
        'or bundle stale `.import` files from this folder with the render output.',
        '',
        '## Re-render',
        '',
        '    python3 tools/sfx/render_weapon_audio.py',
        '',
        'The render is deterministic (byte-identical across runs) and uses only the',
        'Python standard library. Numerical loudness/headroom checks do not replace',
        'human listening verification (listening status remains pending).',
        '',
    ]
    return '\n'.join(lines)


def render_set(out_dir, recipe_path=None):
    if recipe_path is None:
        recipe_path = DEFAULT_RECIPE_PATH
    cfg = composer.load_recipes(recipe_path)
    recipes = cfg.get('recipes', {})
    jobs = build_jobs(cfg)
    loud = cfg.get('loudness', composer.DEFAULT_LOUDNESS)
    peak_limit = float(loud.get('peak_dbfs', cfg.get('peak_dbfs', -1.0)))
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
            'loudness_dbfs': stats['loudness_dbfs'],
            'target_loudness_dbfs': stats['target_loudness_dbfs'],
            'loudness_error_db': stats['loudness_error_db'],
            'limiter_reduction_db': stats['limiter_reduction_db'],
            'loop': bool(stats['loop']),
        })

    manifest = {
        'version': 2,
        'generator': 'tools/sfx/render_weapon_audio.py',
        'composer': 'tools/sfx/weapon_composer.py',
        'recipes_file': 'tools/sfx/weapon_recipes.json',
        'sample_rate': composer.SR,
        'bit_depth': 16,
        'channels': 1,
        'peak_dbfs_limit': peak_limit,
        'size_budget_bytes': SIZE_BUDGET_BYTES,
        'layer_names': list(LAYER_NAMES),
        'loop_layer': LOOP_LAYER,
        'variation_labels': 'v1-based',
        'variation_contract': cfg.get('variation_contract', {}),
        'loudness': loud,
        'aliases': cfg.get('aliases', {}),
        'archetypes': list(cfg.get('archetypes', [])),
        'legacy_modifier_recipes': list(cfg.get('legacy_modifier_recipes', [])),
        'element_recipes': cfg.get('element_recipes', {}),
        'accent_recipes': cfg.get('accent_recipes', {}),
        'overdrive_finales': cfg.get('overdrive_finales', {}),
        'evolution_cues': cfg.get('evolution_cues', {}),
        'synergy_cues': cfg.get('synergy_cues', {}),
        'composer_seeds': recipe_seeds,
        'files': files,
    }
    manifest_path = os.path.join(out_dir, 'manifest.json')
    with open(manifest_path, 'w', encoding='utf-8', newline='\n') as handle:
        json.dump(manifest, handle, indent=2, sort_keys=True)
        handle.write('\n')

    readme_path = os.path.join(out_dir, 'README.md')
    with open(readme_path, 'w', encoding='utf-8', newline='\n') as handle:
        handle.write(build_readme(cfg, manifest))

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
    print('%d wav files, %.2f MB, %d recipes -> %s' % (
        len(manifest['files']), total / (1024.0 * 1024.0), len(manifest['composer_seeds']), args.out))


if __name__ == '__main__':
    main()
