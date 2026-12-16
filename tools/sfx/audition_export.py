#!/usr/bin/env python3
"""Offline reference renderer for weapon audition plans (WI-AUDIO-AUDITION).

This is an offline reference tool, not the runtime mixer proof. It resolves
authored 1-based variations and declarative aliases from the recipe/manifest
contract, drives a VoiceBudget with the real WAV layer durations, renders only
admitted audible voice segments (with bounded 15 ms steal fades), applies the
reviewed composer bus headroom/limiter, and writes one 16-bit mono 44.1 kHz WAV.

CLI:
    python3 tools/sfx/audition_export.py --weapon mirror_engine \
        --modifiers split,pierce --charge 2 --scenario dense_combat \
        --seed 7 --out audition.wav

Prints a deterministic JSON report with final PCM peak/clipping, raw pre-limiter
overload, limiter metrics, actual concurrent voices and admissions.
"""
import argparse
import array
import json
import math
import os
import sys
import tempfile
import wave
import zlib

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
RECIPE_PATH = os.path.join(HERE, 'weapon_recipes.json')
DEFAULT_WAV_DIR = os.path.join(ROOT, 'assets', 'audio', 'weapons')
SR = 44100

LAYER_NAMES = [
    'attack', 'body', 'element', 'accent',
    'charge_start', 'charge_sustain', 'charge_threshold',
    'release', 'impact', 'tail', 'reflect', 'overload',
]
VARIATION_LABELS = (1, 2)
STEAL_FADE_S = 0.015
WINDOW_S = 0.05
MAX_CHARGE_STAGE = 4
TIME_EPSILON = 1e-9

SCENARIOS = ['single', 'rapid_fire', 'compare', 'dense_combat']
SCENARIO_DURATION = {
    'single': 1.2,
    'rapid_fire': 2.0,
    'compare': 1.8,
    'dense_combat': 2.0,
}
RAPID_FIRE_COUNT = 8
RAPID_FIRE_PERIOD_S = 0.12
COMPARE_SECOND_BLOCK_S = 0.8
DENSE_SHOT_COUNT = 40
DENSE_SHOT_PERIOD_S = 0.025

CHARGE_STAGES = {
    0: [],
    1: ['charge_start'],
    2: ['charge_start', 'charge_sustain'],
    3: ['charge_start', 'charge_sustain', 'charge_threshold'],
    4: ['charge_start', 'charge_sustain', 'charge_threshold', 'release', 'overload'],
}
CHARGE_PRE_OFFSETS = {
    'charge_start': 0.0,
    'charge_sustain': 0.08,
    'charge_threshold': 0.18,
}
CHARGE_RELEASE_OFFSET_S = 0.30
OVERLOAD_OFFSET_S = 0.05

WEAPON_SHOT_LAYERS = ['attack', 'body', 'element', 'impact', 'tail']
WEAPON_LAYER_OFFSETS = {
    'attack': 0.0,
    'body': 0.01,
    'element': 0.02,
    'impact': 0.06,
    'tail': 0.08,
}
# Modifier/element accent cues only author the `accent` layer in the committed
# bank. Legacy modifier recipes may carry other layers in recipe JSON data, but
# they are not authored/rendered modifier layers and must never be requested.
MODIFIER_LAYERS = {
    'split': ['accent'],
    'ricochet': ['accent'],
    'pierce': ['accent'],
    'chain': ['accent'],
    'homing': ['accent'],
    'returning': ['accent'],
    'perfect_reflect': ['accent'],
}
MODIFIER_LAYER_OFFSETS = {
    'accent': 0.015,
}
MODIFIER_GAIN_SCALE = 0.65

TIER_BY_LAYER = {
    'attack': 4,
    'body': 4,
    'element': 4,
    'accent': 5,
    'charge_start': 4,
    'charge_sustain': 4,
    'charge_threshold': 4,
    'release': 4,
    'impact': 6,
    'tail': 7,
    'reflect': 5,
    'overload': 6,
}
LAYER_GAIN = {
    'attack': 0.80,
    'body': 0.85,
    'element': 0.65,
    'accent': 0.60,
    'charge_start': 0.70,
    'charge_sustain': 0.60,
    'charge_threshold': 0.75,
    'release': 0.80,
    'impact': 0.70,
    'tail': 0.60,
    'reflect': 0.70,
    'overload': 0.90,
}

BUDGET_MAX_VOICES = 24
BUDGET_COALESCE_WINDOW_S = 0.04
BUDGET_DEFAULT_VOICE_S = 0.2
BUDGET_TIME_EPSILON = 1e-6
BUDGET_PROTECTED_MAX_TIER = 2
BUDGET_TIER_CAPS = {1: 3, 2: 3, 3: 4, 4: 6, 5: 5, 6: 6, 7: 6}

_RECIPE_CACHE = None


def _load_base_recipes():
    global _RECIPE_CACHE
    if _RECIPE_CACHE is None:
        with open(RECIPE_PATH, 'r', encoding='utf-8') as handle:
            _RECIPE_CACHE = json.load(handle)
    return _RECIPE_CACHE


def load_reference_config(wav_dir=None):
    """Recipe contract, with manifest declarative maps overlaid when present."""
    base = _load_base_recipes()
    cfg = dict(base)
    if wav_dir is not None:
        manifest_path = os.path.join(wav_dir, 'manifest.json')
        if os.path.isfile(manifest_path):
            with open(manifest_path, 'r', encoding='utf-8') as handle:
                manifest = json.load(handle)
            for key in ('aliases', 'variation_contract', 'element_recipes',
                        'accent_recipes', 'overdrive_finales', 'evolution_cues',
                        'synergy_cues', 'loudness', 'layer_names', 'loop_layer'):
                if key in manifest:
                    cfg[key] = manifest[key]
    return cfg


def hash_u32(text):
    value = 2166136261
    for byte in text.encode('utf-8'):
        value ^= byte
        value = (value * 16777619) & 0xffffffff
    return value


def variation_for(plan_seed, recipe, layer, shot_index, variation_labels=None):
    """Deterministic authored 1-based variation selection (never v0/v3)."""
    if isinstance(plan_seed, bool) or not isinstance(plan_seed, int):
        raise ValueError('plan_seed must be an integer')
    labels = tuple(VARIATION_LABELS if variation_labels is None else variation_labels)
    if not labels:
        raise ValueError('No authored variations for %s:%s' % (recipe, layer))
    for label in labels:
        if isinstance(label, bool) or not isinstance(label, int) or label < 1:
            raise ValueError('Variation labels must be positive 1-based integers')
    key = '%d|%s|%s|%d' % (plan_seed, recipe, layer, shot_index)
    return labels[hash_u32(key) % len(labels)]


def canonical_recipe_id(cfg, name):
    if not isinstance(name, str) or name == '':
        raise ValueError('Unknown recipe: %r' % (name,))
    resolved = cfg.get('aliases', {}).get(name, name)
    if resolved not in cfg.get('recipes', {}):
        raise ValueError('Unknown recipe: %s' % name)
    return resolved


def resolve_weapon_id(cfg, weapon_id):
    if not isinstance(weapon_id, str) or weapon_id == '':
        raise ValueError('Unknown weapon recipe/alias: %r' % (weapon_id,))
    recipe_id = cfg.get('aliases', {}).get(weapon_id, weapon_id)
    if recipe_id not in cfg.get('recipes', {}) or recipe_id not in cfg.get('archetypes', []):
        raise ValueError('Unknown weapon recipe/alias: %s' % weapon_id)
    recipe = cfg['recipes'][recipe_id]
    if str(recipe.get('kind', 'weapon')) != 'weapon':
        raise ValueError('Recipe is not a weapon: %s' % weapon_id)
    return recipe_id


def resolve_modifier_cue(cfg, mod_id):
    """Resolve a modifier/element audio accent key to (recipe, 'accent')."""
    if not isinstance(mod_id, str) or mod_id == '':
        raise ValueError('Unknown modifier/element accent: %r' % (mod_id,))
    accents = cfg.get('accent_recipes', {})
    elements = cfg.get('element_recipes', {})
    recipe_id = None
    if mod_id in accents:
        target = accents[mod_id]
        recipe_id = target.get('recipe')
        layer = target.get('layer', 'accent')
    elif mod_id in elements:
        target = elements[mod_id]
        recipe_id = target.get('recipe')
        layer = 'accent'
    elif mod_id in cfg.get('recipes', {}):
        recipe = cfg['recipes'][mod_id]
        kind = str(recipe.get('kind', 'weapon'))
        if kind in ('modifier', 'element'):
            recipe_id = mod_id
            layer = 'accent'
    if recipe_id is None or layer != 'accent':
        raise ValueError('Unknown modifier/element accent: %s' % mod_id)
    if recipe_id not in cfg.get('recipes', {}):
        raise ValueError('Modifier accent %s targets unknown recipe %s' % (mod_id, recipe_id))
    recipe = cfg['recipes'][recipe_id]
    if str(recipe.get('kind', 'weapon')) not in ('modifier', 'element'):
        raise ValueError('Accent %s does not resolve to a modifier/element recipe' % mod_id)
    if 'accent' not in recipe.get('layers', {}):
        raise ValueError('Recipe %s has no authored accent layer' % recipe_id)
    return recipe_id, 'accent'


def authored_variations(cfg, recipe_id, layer):
    """Return authored 1-based variation labels for a recipe/layer pair."""
    recipes = cfg.get('recipes', {})
    if recipe_id not in recipes:
        raise ValueError('Unknown recipe: %s' % recipe_id)
    recipe = recipes[recipe_id]
    kind = str(recipe.get('kind', 'weapon'))
    contract = cfg.get('variation_contract', {})
    if kind == 'weapon':
        layer_names = cfg.get('layer_names', list(recipe.get('layers', {}).keys()))
        if layer not in layer_names or layer not in recipe.get('layers', {}):
            raise ValueError('Unauthored layer %s:%s' % (recipe_id, layer))
        v2_layers = set(contract.get('archetype_v2_layers', []))
        labels = tuple(VARIATION_LABELS) if layer in v2_layers else (1,)
    elif kind == 'modifier':
        if layer != 'accent' or 'accent' not in recipe.get('layers', {}):
            raise ValueError('Unauthored modifier layer %s:%s' % (recipe_id, layer))
        labels = tuple(int(v) for v in contract.get('modifier_variations', VARIATION_LABELS))
    elif kind == 'element':
        element_layers = set(contract.get('element_layers', ['element', 'accent']))
        if layer not in element_layers or layer not in recipe.get('layers', {}):
            raise ValueError('Unauthored element layer %s:%s' % (recipe_id, layer))
        labels = tuple(int(v) for v in contract.get('element_variations', VARIATION_LABELS))
    else:
        raise ValueError('Unsupported recipe kind for %s: %s' % (recipe_id, kind))
    return labels


def validate_authored_variation(cfg, recipe_id, layer, variation):
    labels = authored_variations(cfg, recipe_id, layer)
    if isinstance(variation, bool) or not isinstance(variation, int) or variation not in labels:
        raise ValueError('Unauthored variation %r for %s:%s (authored: %s)' % (
            variation, recipe_id, layer, ', '.join(str(v) for v in labels)))
    return labels


def _append_layer(events, cfg, plan_seed, shot_index, recipe_id, layer, t, gain_scale):
    if layer not in TIER_BY_LAYER:
        return
    labels = authored_variations(cfg, recipe_id, layer)
    variation = variation_for(plan_seed, recipe_id, layer, shot_index, labels)
    events.append({
        't': float(t),
        'recipe': recipe_id,
        'layer': layer,
        'variation': variation,
        'tier': TIER_BY_LAYER[layer],
        'gain': LAYER_GAIN[layer] * gain_scale,
    })


def _validate_common_inputs(modifier_ids, charge_stage, scenario, plan_seed):
    if scenario not in SCENARIOS:
        raise ValueError('Unknown scenario: %s (expected one of %s)' % (
            scenario, ', '.join(SCENARIOS)))
    if isinstance(charge_stage, bool) or not isinstance(charge_stage, int):
        raise ValueError('charge stage must be an integer 0..%d' % MAX_CHARGE_STAGE)
    if charge_stage < 0 or charge_stage > MAX_CHARGE_STAGE:
        raise ValueError('charge stage out of range 0..%d: %s' % (MAX_CHARGE_STAGE, charge_stage))
    if isinstance(plan_seed, bool) or not isinstance(plan_seed, int):
        raise ValueError('plan_seed must be an integer')
    if not isinstance(modifier_ids, (list, tuple)):
        raise ValueError('modifier_ids must be a list or tuple')


def _append_shot(events, cfg, weapon_id, modifier_cues, charge_stage, trigger_t,
                 use_modifiers, plan_seed, shot_index):
    stage = max(0, min(MAX_CHARGE_STAGE, int(charge_stage)))
    release_t = trigger_t
    if stage > 0:
        for layer in CHARGE_STAGES[stage]:
            if layer in ('release', 'overload'):
                continue
            offset = CHARGE_PRE_OFFSETS.get(layer, 0.0)
            _append_layer(events, cfg, plan_seed, shot_index, weapon_id, layer,
                          trigger_t + offset, 1.0)
        release_t = trigger_t + CHARGE_RELEASE_OFFSET_S
    for layer in WEAPON_SHOT_LAYERS:
        offset = WEAPON_LAYER_OFFSETS.get(layer, 0.0)
        _append_layer(events, cfg, plan_seed, shot_index, weapon_id, layer,
                      release_t + offset, 1.0)
    if use_modifiers:
        mod_index = 0
        for mod_id, recipe_id, layer in modifier_cues:
            offset = MODIFIER_LAYER_OFFSETS.get(layer, 0.015)
            offset += 0.005 * mod_index
            _append_layer(events, cfg, plan_seed, shot_index, recipe_id, layer,
                          release_t + offset, MODIFIER_GAIN_SCALE)
            mod_index += 1
    if stage >= 4:
        _append_layer(events, cfg, plan_seed, shot_index, weapon_id, 'release', release_t, 1.0)
        _append_layer(events, cfg, plan_seed, shot_index, weapon_id, 'overload',
                      release_t + OVERLOAD_OFFSET_S, 1.0)


def build_events(weapon_id, modifier_ids, charge_stage, scenario, plan_seed, cfg=None):
    if cfg is None:
        cfg = load_reference_config(DEFAULT_WAV_DIR)
    _validate_common_inputs(modifier_ids, charge_stage, scenario, plan_seed)
    resolved_weapon = resolve_weapon_id(cfg, weapon_id)
    modifier_cues = []
    for raw_mod in modifier_ids:
        if raw_mod == '':
            continue
        if not isinstance(raw_mod, str):
            raise ValueError('Unknown modifier/element accent: %r' % (raw_mod,))
        recipe_id, layer = resolve_modifier_cue(cfg, raw_mod)
        modifier_cues.append((raw_mod, recipe_id, layer))

    events = []
    if scenario == 'single':
        _append_shot(events, cfg, resolved_weapon, modifier_cues, charge_stage, 0.0,
                     True, plan_seed, 0)
    elif scenario == 'rapid_fire':
        for i in range(RAPID_FIRE_COUNT):
            _append_shot(events, cfg, resolved_weapon, modifier_cues, charge_stage,
                         i * RAPID_FIRE_PERIOD_S, True, plan_seed, i)
    elif scenario == 'compare':
        _append_shot(events, cfg, resolved_weapon, modifier_cues, charge_stage, 0.0,
                     False, plan_seed, 0)
        _append_shot(events, cfg, resolved_weapon, modifier_cues, charge_stage,
                     COMPARE_SECOND_BLOCK_S, True, plan_seed, 1)
    elif scenario == 'dense_combat':
        for i in range(DENSE_SHOT_COUNT):
            _append_shot(events, cfg, resolved_weapon, modifier_cues, charge_stage,
                         i * DENSE_SHOT_PERIOD_S, True, plan_seed, i)
    events.sort(key=lambda e: (e['t'], e['recipe'], e['layer'], e['variation'], e['tier']))
    return events


class _Voice:
    __slots__ = ('id', 'hook', 'tier', 'key', 'order', 'started_at',
                 'ends_at', 'coalesced_count')

    def __init__(self, voice_id, hook, tier, key, order, started_at, ends_at):
        self.id = voice_id
        self.hook = hook
        self.tier = tier
        self.key = key
        self.order = order
        self.started_at = started_at
        self.ends_at = ends_at
        self.coalesced_count = 0


class VoiceBudget:
    """Python mirror of src/audio/voice_budget.gd."""

    def __init__(self):
        self.max_voices = BUDGET_MAX_VOICES
        self.coalesce_window_s = BUDGET_COALESCE_WINDOW_S
        self.default_voice_s = BUDGET_DEFAULT_VOICE_S
        self._tier_caps = dict(BUDGET_TIER_CAPS)
        self._voices = []
        self._last_key = {}
        self._next_id = 1
        self._next_order = 0

    def _tier_cap(self, tier):
        return int(self._tier_caps.get(tier, self.max_voices))

    def _voice_by_id(self, voice_id):
        for voice in self._voices:
            if voice.id == voice_id:
                return voice
        return None

    def _count_in_tier(self, tier):
        return sum(1 for voice in self._voices if voice.tier == tier)

    def _pick_victim(self, incoming_tier):
        best = None
        for voice in self._voices:
            if voice.tier <= BUDGET_PROTECTED_MAX_TIER:
                continue
            if voice.tier < incoming_tier:
                continue
            if best is None:
                best = voice
            elif voice.tier > best.tier:
                best = voice
            elif voice.tier == best.tier and voice.order < best.order:
                best = voice
        return best

    def prune(self, now_s):
        self._voices = [v for v in self._voices if v.ends_at > now_s]
        stale = []
        for key, rec in self._last_key.items():
            if (now_s - rec['time'] > self.coalesce_window_s + BUDGET_TIME_EPSILON
                    or self._voice_by_id(rec['voice_id']) is None):
                stale.append(key)
        for key in stale:
            del self._last_key[key]

    def active_count(self, now_s):
        self.prune(now_s)
        return len(self._voices)

    def request(self, hook, tier, now_s, key, length_s=-1.0):
        t = max(1, min(7, int(tier)))
        duration = self.default_voice_s if length_s < 0.0 else max(float(length_s), 0.0)
        self.prune(now_s)
        if key != '':
            prev = self._last_key.get(key)
            if prev is not None:
                elapsed = now_s - prev['time']
                if 0.0 <= elapsed <= self.coalesce_window_s + BUDGET_TIME_EPSILON:
                    live = self._voice_by_id(prev['voice_id'])
                    if live is not None:
                        live.coalesced_count += 1
                        return {'play': False, 'steal_voice_id': -1,
                                'coalesced_count': live.coalesced_count}
        stolen_id = -1
        if len(self._voices) >= self.max_voices or self._count_in_tier(t) >= self._tier_cap(t):
            victim = self._pick_victim(t)
            if victim is None:
                return {'play': False, 'steal_voice_id': -1, 'coalesced_count': 0}
            stolen_id = victim.id
            self._voices.remove(victim)
        voice = _Voice(self._next_id, hook, t, key, self._next_order, now_s,
                       now_s + duration)
        self._next_id += 1
        self._next_order += 1
        self._voices.append(voice)
        if key != '':
            self._last_key[key] = {'time': now_s, 'voice_id': voice.id}
        return {'play': True, 'steal_voice_id': stolen_id, 'coalesced_count': 0}


def _read_wav(path):
    try:
        with wave.open(path, 'rb') as handle:
            channels = handle.getnchannels()
            width = handle.getsampwidth()
            rate = handle.getframerate()
            frames = handle.getnframes()
            raw = handle.readframes(frames)
    except (wave.Error, OSError) as exc:
        raise ValueError('Could not read WAV %s: %s' % (path, exc))
    if channels != 1 or width != 2 or rate != SR:
        raise ValueError('Expected 16-bit mono 44.1 kHz WAV: %s' % path)
    samples = array.array('h')
    samples.frombytes(raw)
    if sys.byteorder != 'little':
        samples.byteswap()
    return samples


def _write_wav(path, pcm):
    data = array.array('h', pcm)
    if sys.byteorder != 'little':
        data.byteswap()
    parent = os.path.dirname(os.path.abspath(path))
    if parent:
        os.makedirs(parent, exist_ok=True)
    with wave.open(path, 'wb') as handle:
        handle.setnchannels(1)
        handle.setsampwidth(2)
        handle.setframerate(SR)
        handle.writeframes(data.tobytes())


def _expected_duration_s(cfg, recipe_id, layer):
    """Exact deterministic length formula for a missing authored asset."""
    if HERE not in sys.path:
        sys.path.insert(0, HERE)
    import weapon_composer as composer
    recipe = cfg['recipes'][recipe_id]
    params = composer.merge_layer(recipe, layer, cfg.get('defaults'))
    dur = float(params.get('dur', 0.2))
    base_n = max(1, int(round(dur * SR)))
    if layer == composer.LOOP_LAYER:
        return base_n / SR
    delay = float(params.get('echo_delay', 0.0) or 0.0)
    mix = float(params.get('echo_mix', 0.0) or 0.0)
    if delay > 0.0 and mix > 0.0:
        tail = float(params.get('echo_tail', 0.0) or 0.0)
        if tail > 0.0:
            tail_n = max(1, int(round(tail * SR)))
        else:
            tail_n = max(1, int(round(delay * SR))) * 2
        base_n += tail_n
    return base_n / SR


class _LayerCache:
    def __init__(self, wav_dir):
        self.wav_dir = wav_dir or DEFAULT_WAV_DIR
        self.temp_dir = tempfile.TemporaryDirectory(prefix='audition_')
        self._samples = {}
        self._durations = {}
        self._rendered = {}
        self._recipes = None
        self.cfg = load_reference_config(self.wav_dir)
        self._composer = None

    def close(self):
        self.temp_dir.cleanup()

    def _load_composer(self):
        if self._composer is None:
            if HERE not in sys.path:
                sys.path.insert(0, HERE)
            import weapon_composer
            self._composer = weapon_composer
        return self._composer

    def _logical_id(self, recipe_id, layer, variation):
        rid = canonical_recipe_id(self.cfg, recipe_id)
        validate_authored_variation(self.cfg, rid, layer, variation)
        filename = '%s__%s__v%d.wav' % (rid, layer, variation)
        return rid, filename

    def duration_s(self, recipe_id, layer, variation):
        rid, filename = self._logical_id(recipe_id, layer, variation)
        key = (rid, layer, variation)
        if key in self._durations:
            return self._durations[key]
        path = os.path.join(self.wav_dir, filename)
        if os.path.isfile(path):
            try:
                with wave.open(path, 'rb') as handle:
                    if (handle.getnchannels() != 1 or handle.getsampwidth() != 2
                            or handle.getframerate() != SR):
                        raise ValueError('Expected 16-bit mono 44.1 kHz WAV: %s' % path)
                    duration = handle.getnframes() / float(SR)
            except (wave.Error, OSError) as exc:
                raise ValueError('Could not read WAV %s: %s' % (path, exc))
        else:
            duration = _expected_duration_s(self.cfg, rid, layer)
        self._durations[key] = duration
        return duration

    def _render_missing(self, recipe_id, layer, variation, filename):
        rid = canonical_recipe_id(self.cfg, recipe_id)
        validate_authored_variation(self.cfg, rid, layer, variation)
        if int(variation) < 1:
            raise ValueError('Variations are 1-based (got v%d)' % variation)
        composer = self._load_composer()
        recipe = self.cfg['recipes'][rid]
        seed = int(recipe.get('seed', zlib.crc32(rid.encode('utf-8')) & 0xffffffff))
        params = composer.merge_layer(recipe, layer, self.cfg.get('defaults'))
        pcm, _stats = composer.render_layer(layer, params, seed, int(variation) - 1, self.cfg)
        path = os.path.join(self.temp_dir.name, filename)
        composer.write_wav(path, pcm)
        return path

    def samples(self, recipe_id, layer, variation):
        rid, filename = self._logical_id(recipe_id, layer, variation)
        if filename in self._samples:
            return self._samples[filename]
        path = os.path.join(self.wav_dir, filename)
        if not os.path.isfile(path):
            if filename not in self._rendered:
                self._rendered[filename] = self._render_missing(
                    rid, layer, variation, filename)
            path = self._rendered[filename]
        data = _read_wav(path)
        self._samples[filename] = data
        return data


def _prune_slot(segments, now_s):
    return [seg for seg in segments
            if seg['start_s'] is not None and seg['end_s'] is not None
            and seg['end_s'] > now_s]


def _max_concurrent(intervals):
    points = []
    for start_s, end_s in intervals:
        if end_s > start_s:
            points.append((start_s, 1))
            points.append((end_s, -1))
    # Ends sort before starts at the same timestamp (half-open intervals).
    points.sort(key=lambda item: (item[0], item[1]))
    current = 0
    maximum = 0
    for _time, delta in points:
        current += delta
        if current > maximum:
            maximum = current
    return maximum


def _plan_with_cache(cache, weapon_id, modifier_ids, charge_stage, scenario, plan_seed):
    cfg = cache.cfg
    events = build_events(weapon_id, modifier_ids, charge_stage, scenario, plan_seed, cfg=cfg)
    duration = float(SCENARIO_DURATION[scenario])
    budget = VoiceBudget()
    slots = [[] for _ in range(BUDGET_MAX_VOICES)]
    voices_by_id = {}
    admitted_records = []
    event_records = []
    played = 0
    coalesced = 0
    denied = 0
    canceled_before_start = 0
    stolen_after_start = 0
    delayed_starts = 0

    for index, event in enumerate(events):
        recipe_id = event['recipe']
        layer = event['layer']
        variation = int(event['variation'])
        t = float(event['t'])
        tier = int(event['tier'])
        actual_length = cache.duration_s(recipe_id, layer, variation)
        hook = '%s:%s' % (recipe_id, layer)
        outcome = budget.request(hook, tier, t, hook, actual_length)
        event_record = dict(event)
        event_record['event_index'] = index
        event_record['admitted'] = bool(outcome['play'])
        event_record['coalesced'] = (not outcome['play']) and outcome['coalesced_count'] > 0
        event_record['denied'] = (not outcome['play']) and outcome['coalesced_count'] == 0
        event_record['voice_id'] = -1
        event_record['actual_start_s'] = None
        event_record['actual_end_s'] = None
        event_record['mixed_duration_s'] = 0.0
        event_record['stolen_at_s'] = None
        event_record['fade_end_s'] = None
        event_record['canceled_before_start'] = False

        if not outcome['play']:
            if outcome['coalesced_count'] > 0:
                coalesced += 1
            else:
                denied += 1
            event_records.append(event_record)
            continue

        played += 1
        voice_id = budget._next_id - 1
        voice = {
            'voice_id': voice_id,
            'event_index': index,
            'hook': hook,
            'recipe': recipe_id,
            'layer': layer,
            'variation': variation,
            'tier': tier,
            'requested_t_s': t,
            'requested_duration_s': actual_length,
            'requested_end_s': t + actual_length,
            'budget_end_s': t + actual_length,
            'gain': float(event['gain']),
            'slot': None,
            'start_s': None,
            'end_s': None,
            'full_duration_s': actual_length,
            'mixed_duration_s': 0.0,
            'stolen_at_s': None,
            'fade_end_s': None,
            'canceled_before_start': False,
        }
        voices_by_id[voice_id] = voice
        admitted_records.append(voice)
        event_record['voice_id'] = voice_id

        for slot_index in range(BUDGET_MAX_VOICES):
            slots[slot_index] = _prune_slot(slots[slot_index], t)

        steal_id = int(outcome['steal_voice_id'])
        slot = None
        start_s = t
        if steal_id >= 0 and steal_id in voices_by_id:
            victim = voices_by_id[steal_id]
            victim['budget_end_s'] = min(float(victim['budget_end_s']), t)
            if victim['slot'] is not None:
                slot = int(victim['slot'])
                slot_segments = slots[slot]
                if victim in slot_segments:
                    if (victim['start_s'] is not None
                            and victim['start_s'] <= t
                            and t < victim['end_s']):
                        if victim['stolen_at_s'] is None:
                            new_end = min(float(victim['end_s']), t + STEAL_FADE_S)
                            victim['end_s'] = new_end
                            victim['stolen_at_s'] = t
                            victim['fade_end_s'] = new_end
                            victim['mixed_duration_s'] = max(0.0, new_end - victim['start_s'])
                            stolen_after_start += 1
                    elif victim['start_s'] is not None and victim['start_s'] > t:
                        slot_segments.remove(victim)
                        victim['start_s'] = None
                        victim['end_s'] = None
                        victim['mixed_duration_s'] = 0.0
                        victim['canceled_before_start'] = True
                        victim['stolen_at_s'] = t
                        canceled_before_start += 1
                    else:
                        if victim in slot_segments:
                            slot_segments.remove(victim)
            if slot is None:
                # Fallback free slot if the stolen record was never assigned.
                for candidate in range(BUDGET_MAX_VOICES):
                    if not slots[candidate]:
                        slot = candidate
                        break
                if slot is None:
                    slot = min(range(BUDGET_MAX_VOICES),
                               key=lambda idx: max(seg['end_s'] for seg in slots[idx]))
            remaining = [seg['end_s'] for seg in slots[slot] if seg['end_s'] is not None]
            start_s = max([t] + remaining)
        else:
            for candidate in range(BUDGET_MAX_VOICES):
                if not slots[candidate]:
                    slot = candidate
                    break
            if slot is None:
                slot = min(range(BUDGET_MAX_VOICES),
                           key=lambda idx: max(seg['end_s'] for seg in slots[idx]))
                start_s = max(t, max(seg['end_s'] for seg in slots[slot]))
                delayed_starts += 1

        if start_s > t + TIME_EPSILON:
            delayed_starts += 1 if steal_id >= 0 else 0
        voice['slot'] = slot
        voice['start_s'] = start_s
        voice['end_s'] = start_s + actual_length
        voice['mixed_duration_s'] = actual_length
        slots[slot].append(voice)
        event_records.append(event_record)

    # Enforce exact sample-schedule ordering per pool slot. Floating-point
    # arithmetic on repeated steal fades can differ by ~1e-17 s; snapping to the
    # previous slot segment end keeps the mixed sample intervals truly bounded.
    for slot_segments in slots:
        segments = sorted(
            [seg for seg in slot_segments
             if seg['start_s'] is not None and seg['end_s'] is not None],
            key=lambda seg: (seg['start_s'], seg['voice_id']))
        previous_end = None
        for seg in segments:
            if previous_end is not None and seg['start_s'] < previous_end:
                delta = previous_end - seg['start_s']
                seg['start_s'] = previous_end
                seg['end_s'] = seg['end_s'] + delta
                if seg['stolen_at_s'] is not None:
                    seg['stolen_at_s'] = seg['stolen_at_s'] + delta
                if seg['fade_end_s'] is not None:
                    seg['fade_end_s'] = seg['fade_end_s'] + delta
                seg['mixed_duration_s'] = max(0.0, seg['end_s'] - seg['start_s'])
            previous_end = seg['end_s']

    audible = []
    for voice in admitted_records:
        if (voice['start_s'] is not None and voice['end_s'] is not None
                and voice['end_s'] > voice['start_s'] + TIME_EPSILON):
            audible.append(voice)
    audible.sort(key=lambda v: (v['start_s'], v['voice_id']))

    by_voice_id = {v['voice_id']: v for v in admitted_records}
    for event_record in event_records:
        voice = by_voice_id.get(event_record['voice_id'])
        if voice is None:
            continue
        event_record['actual_start_s'] = voice['start_s']
        event_record['actual_end_s'] = voice['end_s']
        event_record['mixed_duration_s'] = (
            max(0.0, voice['end_s'] - voice['start_s'])
            if voice['start_s'] is not None and voice['end_s'] is not None else 0.0)
        event_record['stolen_at_s'] = voice['stolen_at_s']
        event_record['fade_end_s'] = voice['fade_end_s']
        event_record['canceled_before_start'] = voice['canceled_before_start']

    actual_intervals = [(v['start_s'], v['end_s']) for v in audible]
    budget_intervals = [(v['requested_t_s'], min(v['budget_end_s'], v['requested_end_s']))
                        for v in admitted_records]
    max_voices = _max_concurrent(actual_intervals)
    budget_max = _max_concurrent(budget_intervals)
    window_count = int(math.ceil(duration / WINDOW_S))
    windows = []
    for window in range(window_count):
        sample_time = (window + 1) * WINDOW_S
        active = sum(1 for voice in audible
                     if voice['start_s'] <= sample_time < voice['end_s'])
        windows.append(active)

    voices_out = []
    for voice in audible:
        voices_out.append({
            'voice_id': voice['voice_id'],
            'event_index': voice['event_index'],
            'hook': voice['hook'],
            'recipe': voice['recipe'],
            'layer': voice['layer'],
            'variation': voice['variation'],
            'tier': voice['tier'],
            'gain': voice['gain'],
            'slot': voice['slot'],
            'requested_t_s': voice['requested_t_s'],
            'start_s': voice['start_s'],
            'end_s': voice['end_s'],
            'mixed_duration_s': voice['mixed_duration_s'],
            'full_duration_s': voice['full_duration_s'],
            'stolen_at_s': voice['stolen_at_s'],
            'fade_end_s': voice['fade_end_s'],
        })

    return {
        'events': event_records,
        'voices': voices_out,
        'windows': windows,
        'duration': duration,
        'max_voices': int(max_voices),
        'budget_max_voices': int(budget_max),
        'played': int(played),
        'coalesced': int(coalesced),
        'denied': int(denied),
        'canceled_before_start': int(canceled_before_start),
        'stolen': int(stolen_after_start),
        'stolen_total': int(stolen_after_start + canceled_before_start),
        'delayed_starts': int(delayed_starts),
    }


def plan_report(weapon_id, modifier_ids, charge_stage, scenario, plan_seed,
                wav_dir=DEFAULT_WAV_DIR):
    cache = _LayerCache(wav_dir)
    try:
        return _plan_with_cache(cache, weapon_id, modifier_ids, charge_stage, scenario, plan_seed)
    finally:
        cache.close()


def _mix_voice_segments(voices, total_frames, cache):
    mix = [0.0] * total_frames
    for voice in sorted(voices, key=lambda v: (v['start_s'], v['voice_id'])):
        samples = cache.samples(voice['recipe'], voice['layer'], int(voice['variation']))
        start_s = float(voice['start_s'])
        end_s = min(float(voice['end_s']), total_frames / float(SR))
        start = int(round(start_s * SR))
        end = min(total_frames, int(round(end_s * SR)), start + len(samples))
        if end <= start:
            continue
        gain = float(voice['gain'])
        scale = gain / 32768.0
        stolen_at = voice.get('stolen_at_s')
        if stolen_at is not None:
            fade_len = max(1e-9, float(voice['end_s']) - float(stolen_at))
        for i in range(end - start):
            sample_time = (start + i) / float(SR)
            factor = 1.0
            if stolen_at is not None and sample_time >= float(stolen_at) - 1e-12:
                factor = max(0.0, min(1.0, (float(voice['end_s']) - sample_time) / fade_len))
            mix[start + i] += float(samples[i]) * scale * factor
    return mix


def _finalize_mix(raw_mix, out_path, cfg):
    raw_peak = max((abs(v) for v in raw_mix), default=0.0)
    raw_clipped = sum(1 for v in raw_mix if v > 1.0 or v < -1.0)
    raw_peak_dbfs = 20.0 * math.log10(raw_peak) if raw_peak > 0.0 else -120.0
    loud = cfg.get('loudness', {})
    peak_limit = float(loud.get('peak_dbfs', cfg.get('peak_dbfs', -1.0)))
    release_ms = float(loud.get('limiter_release_ms', 40.0))
    max_int = int(math.floor(10.0 ** (peak_limit / 20.0) * 32767.0 + 1e-9))
    safe_ceiling_dbfs = 20.0 * math.log10(max_int / 32768.0)
    if HERE not in sys.path:
        sys.path.insert(0, HERE)
    import weapon_composer as composer
    final_floats, limiter_stats = composer.master_bus(raw_mix, safe_ceiling_dbfs, release_ms)
    pcm = array.array('h')
    final_clipped = 0
    peak_int = 0
    append = pcm.append
    for value in final_floats:
        if value > 1.0 or value < -1.0:
            final_clipped += 1
            value = 1.0 if value > 0.0 else -1.0
        q = int(round(value * 32767.0))
        if q > 32767:
            q = 32767
            final_clipped += 1
        elif q < -32768:
            q = -32768
            final_clipped += 1
        if abs(q) > peak_int:
            peak_int = abs(q)
        append(q)
    _write_wav(out_path, pcm)
    peak_dbfs = 20.0 * math.log10(peak_int / 32768.0) if peak_int > 0 else -120.0
    return {
        'peak_dbfs': round(peak_dbfs, 4),
        'clipped_samples': int(final_clipped),
        'raw_peak_dbfs': round(raw_peak_dbfs, 4),
        'raw_clipped_samples': int(raw_clipped),
        'raw_overload': bool(raw_clipped > 0),
        'limiter_reduction_db': round(float(limiter_stats.get('max_reduction_db', 0.0)), 4),
        'limited_samples': int(limiter_stats.get('limited_samples', 0)),
        'sample_rate': SR,
        'channels': 1,
        'bit_depth': 16,
    }


def render_plan(weapon_id, modifier_ids, charge_stage, scenario, plan_seed,
                out_path, wav_dir=DEFAULT_WAV_DIR):
    cache = _LayerCache(wav_dir)
    try:
        report = _plan_with_cache(cache, weapon_id, modifier_ids, charge_stage, scenario, plan_seed)
        total_frames = int(round(report['duration'] * SR))
        raw_mix = _mix_voice_segments(report['voices'], total_frames, cache)
        mix_stats = _finalize_mix(raw_mix, out_path, cache.cfg)
    finally:
        cache.close()
    report.update(mix_stats)
    report['mixed_voices'] = len(report['voices'])
    report['events_total'] = len(report['events'])
    report['listening_status'] = 'pending'
    report['runtime_mixer_proof'] = False
    return report


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__,
                                     formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument('--weapon', default='mirror_engine', help='weapon recipe id or alias')
    parser.add_argument('--modifiers', default='', help='comma-separated modifier/element accent keys')
    parser.add_argument('--charge', '--charge-stage', dest='charge', type=int, default=0,
                        help='charge stage 0-4')
    parser.add_argument('--scenario', default='single',
                        choices=SCENARIOS, help='audition scenario')
    parser.add_argument('--seed', type=int, default=7, help='deterministic plan seed')
    parser.add_argument('--out', required=True, help='output mixed WAV path')
    parser.add_argument('--wav-dir', default=DEFAULT_WAV_DIR,
                        help='directory holding <recipe>__<layer>__v<k>.wav (1-based)')
    args = parser.parse_args(argv)
    modifier_ids = [part.strip() for part in args.modifiers.split(',') if part.strip()]
    try:
        report = render_plan(args.weapon, modifier_ids, args.charge, args.scenario,
                             args.seed, args.out, args.wav_dir)
    except ValueError as exc:
        sys.exit(str(exc))
    print(json.dumps(report, sort_keys=True))


if __name__ == '__main__':
    main()
