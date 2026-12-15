#!/usr/bin/env python3
"""Offline renderer for EVO-AUD-4 weapon audition plans.

Mirrors src/audio/audition/audition_plan.gd: the same deterministic layer
events, VoiceBudget simulation and 50 ms voice windows. Missing WAV layers are
rendered into a temporary directory with tools/sfx/weapon_composer.py, then all
events are mixed into one 16-bit mono 44.1 kHz WAV.

CLI:
    python3 tools/sfx/audition_export.py --weapon mirror_engine \
        --modifiers split,pierce --charge 2 --scenario dense_combat \
        --seed 7 --out audition.wav

Prints a JSON report: {"peak_dbfs", "clipped_samples", "max_voices"}.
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
VARIATION_COUNT = 4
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
MODIFIER_LAYERS = {
    'split': ['accent'],
    'ricochet': ['accent'],
    'pierce': ['accent'],
    'chain': ['accent', 'impact'],
    'homing': ['accent'],
    'returning': ['accent', 'reflect'],
    'perfect_reflect': ['accent', 'reflect'],
}
MODIFIER_LAYER_OFFSETS = {
    'accent': 0.015,
    'impact': 0.065,
    'reflect': 0.10,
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
LAYER_LENGTH_S = {
    'attack': 0.12,
    'body': 0.30,
    'element': 0.32,
    'accent': 0.12,
    'charge_start': 0.30,
    'charge_sustain': 0.42,
    'charge_threshold': 0.16,
    'release': 0.28,
    'impact': 0.16,
    'tail': 0.40,
    'reflect': 0.24,
    'overload': 0.55,
}

BUDGET_MAX_VOICES = 24
BUDGET_COALESCE_WINDOW_S = 0.04
BUDGET_DEFAULT_VOICE_S = 0.2
BUDGET_TIME_EPSILON = 1e-6
BUDGET_PROTECTED_MAX_TIER = 2
BUDGET_TIER_CAPS = {1: 3, 2: 3, 3: 4, 4: 6, 5: 5, 6: 6, 7: 6}


def hash_u32(text):
    value = 2166136261
    for byte in text.encode('utf-8'):
        value ^= byte
        value = (value * 16777619) & 0xffffffff
    return value


def variation_for(plan_seed, recipe, layer, shot_index):
    key = '%d|%s|%s|%d' % (plan_seed, recipe, layer, shot_index)
    return hash_u32(key) % VARIATION_COUNT


def _append_layer(events, plan_seed, shot_index, recipe, layer, t, gain_scale):
    if layer not in TIER_BY_LAYER:
        return
    events.append({
        't': float(t),
        'recipe': recipe,
        'layer': layer,
        'variation': variation_for(plan_seed, recipe, layer, shot_index),
        'tier': TIER_BY_LAYER[layer],
        'gain': LAYER_GAIN[layer] * gain_scale,
    })


def _append_shot(events, weapon_id, modifier_ids, charge_stage, trigger_t,
                 use_modifiers, plan_seed, shot_index):
    stage = max(0, min(MAX_CHARGE_STAGE, int(charge_stage)))
    release_t = trigger_t
    if stage > 0:
        for layer in CHARGE_STAGES[stage]:
            if layer in ('release', 'overload'):
                continue
            offset = CHARGE_PRE_OFFSETS.get(layer, 0.0)
            _append_layer(events, plan_seed, shot_index, weapon_id, layer,
                          trigger_t + offset, 1.0)
        release_t = trigger_t + CHARGE_RELEASE_OFFSET_S
    for layer in WEAPON_SHOT_LAYERS:
        offset = WEAPON_LAYER_OFFSETS.get(layer, 0.0)
        _append_layer(events, plan_seed, shot_index, weapon_id, layer,
                      release_t + offset, 1.0)
    if use_modifiers:
        mod_index = 0
        for raw_mod in modifier_ids:
            mod_id = str(raw_mod)
            if mod_id == '':
                continue
            for layer in MODIFIER_LAYERS.get(mod_id, ['accent']):
                offset = MODIFIER_LAYER_OFFSETS.get(layer, 0.015)
                offset += 0.005 * mod_index
                _append_layer(events, plan_seed, shot_index, mod_id, layer,
                              release_t + offset, MODIFIER_GAIN_SCALE)
            mod_index += 1
    if stage >= 4:
        _append_layer(events, plan_seed, shot_index, weapon_id, 'release', release_t, 1.0)
        _append_layer(events, plan_seed, shot_index, weapon_id, 'overload',
                      release_t + OVERLOAD_OFFSET_S, 1.0)


def build_events(weapon_id, modifier_ids, charge_stage, scenario, plan_seed):
    events = []
    if scenario not in SCENARIOS:
        return events
    if scenario == 'single':
        _append_shot(events, weapon_id, modifier_ids, charge_stage, 0.0, True, plan_seed, 0)
    elif scenario == 'rapid_fire':
        for i in range(RAPID_FIRE_COUNT):
            _append_shot(events, weapon_id, modifier_ids, charge_stage,
                         i * RAPID_FIRE_PERIOD_S, True, plan_seed, i)
    elif scenario == 'compare':
        _append_shot(events, weapon_id, modifier_ids, charge_stage, 0.0, False, plan_seed, 0)
        _append_shot(events, weapon_id, modifier_ids, charge_stage,
                     COMPARE_SECOND_BLOCK_S, True, plan_seed, 1)
    elif scenario == 'dense_combat':
        for i in range(DENSE_SHOT_COUNT):
            _append_shot(events, weapon_id, modifier_ids, charge_stage,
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


def plan_report(weapon_id, modifier_ids, charge_stage, scenario, plan_seed):
    events = build_events(weapon_id, modifier_ids, charge_stage, scenario, plan_seed)
    duration = float(SCENARIO_DURATION.get(scenario, 1.2))
    window_count = int(math.ceil(duration / WINDOW_S))
    budget = VoiceBudget()
    windows = []
    coalesced = 0
    denied = 0
    played = 0
    max_active = 0
    index = 0

    def request_event(event):
        layer = event['layer']
        recipe = event['recipe']
        hook = '%s:%s' % (recipe, layer)
        length_s = LAYER_LENGTH_S.get(layer, BUDGET_DEFAULT_VOICE_S)
        return budget.request(hook, int(event['tier']), float(event['t']), hook, length_s)

    for window in range(window_count):
        sample_time = (window + 1) * WINDOW_S
        while index < len(events) and events[index]['t'] <= sample_time + TIME_EPSILON:
            outcome = request_event(events[index])
            if outcome['play']:
                played += 1
            elif outcome['coalesced_count'] > 0:
                coalesced += 1
            else:
                denied += 1
            index += 1
        active = budget.active_count(sample_time)
        windows.append(active)
        if active > max_active:
            max_active = active
    while index < len(events):
        outcome = request_event(events[index])
        if outcome['play']:
            played += 1
        elif outcome['coalesced_count'] > 0:
            coalesced += 1
        else:
            denied += 1
        index += 1
    return {
        'events': events,
        'windows': windows,
        'max_voices': max_active,
        'coalesced': coalesced,
        'denied': denied,
        'played': played,
        'duration': duration,
    }


def _read_wav(path):
    with wave.open(path, 'rb') as handle:
        channels = handle.getnchannels()
        width = handle.getsampwidth()
        rate = handle.getframerate()
        frames = handle.getnframes()
        raw = handle.readframes(frames)
    if channels != 1 or width != 2 or rate != SR:
        raise ValueError('Expected 16-bit mono 44.1 kHz WAV: %s' % path)
    samples = array.array('h')
    samples.frombytes(raw)
    if sys.byteorder != 'little':
        samples.byteswap()
    return samples


class _LayerCache:
    def __init__(self, wav_dir):
        self.wav_dir = wav_dir
        self.temp_dir = tempfile.TemporaryDirectory(prefix='audition_')
        self._samples = {}
        self._rendered = {}
        self._recipes = None

    def close(self):
        self.temp_dir.cleanup()

    def _load_recipes(self):
        if self._recipes is None:
            if HERE not in sys.path:
                sys.path.insert(0, HERE)
            import weapon_composer
            self._composer = weapon_composer
            self._recipes = weapon_composer.load_recipes(RECIPE_PATH)
        return self._recipes

    def _render_missing(self, recipe_id, layer, variation, filename):
        cfg = self._load_recipes()
        recipe = cfg.get('recipes', {}).get(recipe_id)
        if recipe is None:
            raise ValueError('Unknown recipe: %s' % recipe_id)
        composer = self._composer
        seed = int(recipe.get('seed', zlib.crc32(recipe_id.encode('utf-8')) & 0xffffffff))
        params = composer.merge_layer(recipe, layer, cfg.get('defaults'))
        pcm, _stats = composer.render_layer(layer, params, seed, variation, cfg)
        path = os.path.join(self.temp_dir.name, filename)
        composer.write_wav(path, pcm)
        return path

    def samples(self, recipe_id, layer, variation):
        filename = '%s__%s__v%d.wav' % (recipe_id, layer, variation)
        if filename in self._samples:
            return self._samples[filename]
        path = os.path.join(self.wav_dir, filename)
        if not os.path.isfile(path):
            if filename not in self._rendered:
                self._rendered[filename] = self._render_missing(
                    recipe_id, layer, variation, filename)
            path = self._rendered[filename]
        data = _read_wav(path)
        self._samples[filename] = data
        return data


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


def render_plan(weapon_id, modifier_ids, charge_stage, scenario, plan_seed,
                out_path, wav_dir=DEFAULT_WAV_DIR):
    report = plan_report(weapon_id, modifier_ids, charge_stage, scenario, plan_seed)
    total_frames = int(round(report['duration'] * SR))
    mix = [0.0] * total_frames
    cache = _LayerCache(wav_dir)
    try:
        for event in report['events']:
            samples = cache.samples(event['recipe'], event['layer'], event['variation'])
            start = int(round(event['t'] * SR))
            gain = float(event['gain'])
            count = min(len(samples), total_frames - start)
            if count <= 0:
                continue
            scale = gain / 32768.0
            for i in range(count):
                mix[start + i] += samples[i] * scale
    finally:
        cache.close()
    clipped = 0
    pcm = array.array('h')
    peak_int = 0
    append = pcm.append
    for value in mix:
        if value > 1.0 or value < -1.0:
            clipped += 1
            value = 1.0 if value > 0.0 else -1.0
        q = int(round(value * 32767.0))
        if q > 32767:
            q = 32767
        elif q < -32768:
            q = -32768
        if abs(q) > peak_int:
            peak_int = abs(q)
        append(q)
    _write_wav(out_path, pcm)
    peak_dbfs = 20.0 * math.log10(peak_int / 32768.0) if peak_int > 0 else -120.0
    return {
        'peak_dbfs': round(peak_dbfs, 4),
        'clipped_samples': clipped,
        'max_voices': int(report['max_voices']),
    }


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__,
                                     formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument('--weapon', default='mirror_engine', help='weapon recipe id')
    parser.add_argument('--modifiers', default='', help='comma-separated modifier ids')
    parser.add_argument('--charge', '--charge-stage', dest='charge', type=int, default=0,
                        help='charge stage 0-4')
    parser.add_argument('--scenario', default='single',
                        choices=SCENARIOS, help='audition scenario')
    parser.add_argument('--seed', type=int, default=7, help='deterministic plan seed')
    parser.add_argument('--out', required=True, help='output mixed WAV path')
    parser.add_argument('--wav-dir', default=DEFAULT_WAV_DIR,
                        help='directory holding <recipe>__<layer>__v<k>.wav')
    args = parser.parse_args(argv)
    modifier_ids = [part.strip() for part in args.modifiers.split(',') if part.strip()]
    report = render_plan(args.weapon, modifier_ids, args.charge, args.scenario,
                         args.seed, args.out, args.wav_dir)
    print(json.dumps(report, sort_keys=True))


if __name__ == '__main__':
    main()
