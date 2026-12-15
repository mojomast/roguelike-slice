#!/usr/bin/env python3
"""Offline modular weapon audio composer (Program E).

Reads tools/sfx/weapon_recipes.json and renders, for every recipe, the twelve
modular weapon layers as 16-bit mono 44.1 kHz WAV files:

    <recipe>__<layer>__v<k>.wav

plus a manifest.json with peak dBFS, RMS, duration and loop flags. Every layer
is described by editable data (oscillator/noise/fm/bell voice, envelope, pitch
motion, filter colour, saturation, echo, gain), and every variation is seeded
from the recipe seed so output is byte-identical across runs.

This module intentionally uses only the Python standard library (no numpy or
scipy) so it runs headless in any Python 3 environment. The synthesis
primitives mirror the semantics of tools/sfx/dsp.py (oscillator shapes, FM,
additive bells, coloured noise, envelopes, one-pole filters, tanh saturation,
feedback delay and peak normalisation).

CLI:
    python3 tools/sfx/weapon_composer.py --out <dir> [--recipe id] [--variations n]
"""
import argparse
from array import array
import json
import math
import os
import sys
import wave
import zlib
from random import Random

SR = 44100
TAU = 2.0 * math.pi

LAYER_NAMES = (
    'attack', 'body', 'element', 'accent',
    'charge_start', 'charge_sustain', 'charge_threshold',
    'release', 'impact', 'tail', 'reflect', 'overload',
)

LOOP_LAYER = 'charge_sustain'

DEFAULT_LAYER = {
    'voice': 'osc', 'wave': 'sine', 'freq': 440.0, 'freq_end': None,
    'pitch_curve': 1.0, 'pw': 0.5, 'ratio': 1.5, 'index': 1.5, 'index_end': None,
    'partials': [[1.0, 1.0], [2.0, 0.35], [3.01, 0.18]], 'shimmer': 0.0,
    'noise_color': 'white', 'dur': 0.2, 'env': 'exp', 'attack': 0.002,
    'decay': 0.15, 'a': 0.005, 'd': 0.08, 's': 0.65, 'r': 0.08,
    'swell_power': 2.0, 'lfo_rate': 0.0, 'lfo_depth': 0.0, 'hp': 25.0,
    'lp': 12000.0, 'bp': None, 'drive': 1.0, 'reverse': False,
    'echo_delay': 0.0, 'echo_feedback': 0.0, 'echo_mix': 0.0, 'echo_tail': 0.0,
    'gain': 0.8,
}

DEFAULT_VARIATION = {
    'detune_cents': 6.0, 'attack_jitter': 0.12,
    'decay_jitter': 0.08, 'gain_jitter_db': 0.8,
}


def n_samples(dur):
    return max(1, int(round(dur * SR)))


def load_recipes(path):
    with open(path, 'r', encoding='utf-8') as handle:
        return json.load(handle)


def merge_layer(recipe, layer_name, global_defaults):
    params = dict(DEFAULT_LAYER)
    if isinstance(global_defaults, dict):
        params.update(global_defaults)
    if isinstance(recipe.get('defaults'), dict):
        params.update(recipe['defaults'])
    params.update(recipe['layers'][layer_name])
    params['loop'] = (layer_name == LOOP_LAYER)
    return params


def layer_seed(recipe_seed, layer_name, variation_index):
    salt = zlib.crc32(layer_name.encode('utf-8')) & 0xffffffff
    return ((int(recipe_seed) * 1000003) ^ salt ^ ((variation_index + 1) * 0x9e3779b1)) & 0xffffffff


def make_envelope(params, n, total_dur, attack_factor, decay_factor):
    kind = str(params.get('env', 'exp'))
    attack = max(0.0, float(params.get('attack', 0.002)) * attack_factor)
    decay = max(1e-4, float(params.get('decay', 0.15)) * decay_factor)
    lfo_rate = float(params.get('lfo_rate', 0.0))
    lfo_depth = float(params.get('lfo_depth', 0.0))
    env = [0.0] * n
    sin = math.sin

    if kind == 'flat':
        for i in range(n):
            value = 1.0
            if lfo_depth:
                value *= 1.0 + lfo_depth * sin(TAU * lfo_rate * (i / SR))
            env[i] = value
        return env

    if kind == 'adsr':
        a = max(0.0, float(params.get('a', 0.005)) * attack_factor)
        d = max(0.0, float(params.get('d', 0.08)) * decay_factor)
        s = float(params.get('s', 0.65))
        r = max(0.0, float(params.get('r', 0.08)))
        rel_start = max(a + d, total_dur - r)
        for i in range(n):
            t = i / SR
            if t < a and a > 0.0:
                value = t / a
            elif t < a + d and d > 0.0:
                value = 1.0 - (1.0 - s) * ((t - a) / d)
            elif t < rel_start:
                value = s
            elif r > 0.0:
                value = s * max(0.0, (total_dur - t) / r)
            else:
                value = 0.0
            if lfo_depth:
                value *= 1.0 + lfo_depth * sin(TAU * lfo_rate * t)
            env[i] = value
        return env

    if kind == 'swell':
        power = max(0.05, float(params.get('swell_power', 2.0)))
        denom = max(1, n - 1)
        for i in range(n):
            value = (i / denom) ** power
            if lfo_depth:
                value *= 1.0 + lfo_depth * sin(TAU * lfo_rate * (i / SR))
            env[i] = value
        return env

    att_n = max(1, int(round(attack * SR)))
    for i in range(n):
        t = i / SR
        value = math.exp(-6.9 * t / decay)
        if i < att_n:
            value *= i / att_n
        if lfo_depth:
            value *= 1.0 + lfo_depth * sin(TAU * lfo_rate * t)
        env[i] = value
    return env


def sweep_freqs(f0, f1, n, curve):
    if f1 <= 0.0:
        f1 = 1.0
    if f0 <= 0.0:
        f0 = 1.0
    if abs(f1 - f0) < 1e-9:
        return [f0] * n
    curve = max(0.05, curve)
    if abs(curve - 1.0) < 1e-9:
        step = (f1 / f0) ** (1.0 / max(1, n - 1))
        freqs = [0.0] * n
        value = f0
        for i in range(n):
            freqs[i] = value
            value *= step
        return freqs
    ratio = f1 / f0
    denom = max(1, n - 1)
    freqs = [0.0] * n
    for i in range(n):
        freqs[i] = f0 * (ratio ** ((i / denom) ** (1.0 / curve)))
    return freqs


def synth_osc(params, n, total_dur, rng, pitch_mult, attack_factor, decay_factor):
    f0 = float(params['freq']) * pitch_mult
    f1_raw = params.get('freq_end')
    f1 = (float(f1_raw) if f1_raw is not None else float(params['freq'])) * pitch_mult
    freqs = sweep_freqs(f0, f1, n, float(params.get('pitch_curve', 1.0)))
    shape = str(params.get('wave', 'sine'))
    pw = float(params.get('pw', 0.5))
    env = make_envelope(params, n, total_dur, attack_factor, decay_factor)
    out = [0.0] * n
    phase = rng.random()
    sin = math.sin
    floor = math.floor
    for i in range(n):
        phase += freqs[i] / SR
        if phase >= 1.0:
            phase -= floor(phase)
        if shape == 'sine':
            value = sin(TAU * phase)
        elif shape == 'tri':
            value = 1.0 - 4.0 * abs(phase - 0.5)
        elif shape == 'saw':
            value = 2.0 * phase - 1.0
        elif shape == 'square':
            value = 1.0 if phase < 0.5 else -1.0
        elif shape == 'pulse':
            value = 1.0 if phase < pw else -1.0
        else:
            raise ValueError('Unknown oscillator wave: %s' % shape)
        out[i] = value * env[i]
    return out


def synth_fm(params, n, total_dur, rng, pitch_mult, attack_factor, decay_factor):
    f0 = float(params['freq']) * pitch_mult
    f1_raw = params.get('freq_end')
    f1 = (float(f1_raw) if f1_raw is not None else float(params['freq'])) * pitch_mult
    freqs = sweep_freqs(f0, f1, n, float(params.get('pitch_curve', 1.0)))
    ratio = float(params.get('ratio', 1.5))
    idx0 = float(params.get('index', 1.5))
    idx1_raw = params.get('index_end')
    idx1 = float(idx1_raw) if idx1_raw is not None else idx0
    env = make_envelope(params, n, total_dur, attack_factor, decay_factor)
    out = [0.0] * n
    carrier = rng.random()
    mod_phase = rng.random()
    sin = math.sin
    floor = math.floor
    denom = max(1, n - 1)
    for i in range(n):
        idx = idx0 + (idx1 - idx0) * (i / denom)
        mod = sin(TAU * mod_phase) * idx
        inst = freqs[i] * (1.0 + ratio * mod)
        if inst < 0.0:
            inst = 0.0
        carrier += inst / SR
        mod_phase += freqs[i] * ratio / SR
        if carrier >= 1.0:
            carrier -= floor(carrier)
        if mod_phase >= 1.0:
            mod_phase -= floor(mod_phase)
        out[i] = sin(TAU * carrier) * env[i]
    return out


def synth_bell(params, n, total_dur, rng, pitch_mult, attack_factor, decay_factor):
    f0 = float(params['freq']) * pitch_mult
    f1_raw = params.get('freq_end')
    f1 = (float(f1_raw) if f1_raw is not None else float(params['freq'])) * pitch_mult
    freqs = sweep_freqs(f0, f1, n, float(params.get('pitch_curve', 1.0)))
    partials = params.get('partials') or [[1.0, 1.0]]
    shimmer = float(params.get('shimmer', 0.0))
    env = make_envelope(params, n, total_dur, attack_factor, decay_factor)
    count = len(partials)
    ratios = [float(p[0]) * (1.0 + shimmer * 0.003 * j) for j, p in enumerate(partials)]
    amps = [float(p[1]) for p in partials]
    phase_offset = rng.random()
    phases = [(phase_offset + j * 0.37) % 1.0 for j in range(count)]
    out = [0.0] * n
    sin = math.sin
    floor = math.floor
    inv_sr = 1.0 / SR
    for i in range(n):
        base_f = freqs[i] * inv_sr
        acc = 0.0
        for j in range(count):
            ph = phases[j] + base_f * ratios[j]
            if ph >= 1.0:
                ph -= floor(ph)
            phases[j] = ph
            acc += amps[j] * sin(TAU * ph)
        out[i] = acc * env[i]
    return out


def synth_noise(params, n, total_dur, rng, attack_factor, decay_factor):
    color = str(params.get('noise_color', 'white'))
    env = make_envelope(params, n, total_dur, attack_factor, decay_factor)
    out = [0.0] * n
    state1 = 0.0
    state2 = 0.0
    rand = rng.random
    if color == 'white':
        for i in range(n):
            out[i] = (rand() * 2.0 - 1.0) * env[i]
    elif color == 'pink':
        for i in range(n):
            white = rand() * 2.0 - 1.0
            state1 += 0.08 * (white - state1)
            state2 += 0.02 * (white - state2)
            out[i] = (0.5 * white + 1.2 * state1 + 2.5 * state2) * env[i]
    elif color == 'brown':
        for i in range(n):
            white = rand() * 2.0 - 1.0
            state1 += 0.02 * (white - state1)
            state2 += 0.004 * (white - state2)
            out[i] = (5.0 * state1 + 12.0 * state2) * env[i]
    else:
        raise ValueError('Unknown noise colour: %s' % color)
    return out


def apply_filters(samples, params):
    hp = float(params.get('hp', 0.0) or 0.0)
    lp = float(params.get('lp', 0.0) or 0.0)
    bp = params.get('bp')
    if isinstance(bp, (list, tuple)) and len(bp) == 2:
        hp = float(bp[0])
        lp = float(bp[1])
    if hp > 20.0:
        alpha = 1.0 - math.exp(-TAU * min(hp, SR * 0.45) / SR)
        state = 0.0
        for i in range(len(samples)):
            state += alpha * (samples[i] - state)
            samples[i] -= state
    if 0.0 < lp < SR * 0.45:
        alpha = 1.0 - math.exp(-TAU * lp / SR)
        state = 0.0
        for i in range(len(samples)):
            state += alpha * (samples[i] - state)
            samples[i] = state
    return samples


def apply_drive(samples, drive):
    if drive is None or drive <= 1.0001:
        return samples
    norm = math.tanh(drive)
    if abs(norm) < 1e-9:
        return samples
    tanh = math.tanh
    for i in range(len(samples)):
        samples[i] = tanh(samples[i] * drive) / norm
    return samples


def apply_echo(samples, delay, feedback, mix_amount, tail):
    if delay <= 0.0 or mix_amount <= 0.0:
        return samples
    d = max(1, int(round(delay * SR)))
    tail_n = n_samples(tail) if tail > 0.0 else d * 2
    out = list(samples) + [0.0] * tail_n
    buffer = [0.0] * d
    idx = 0
    feedback = max(0.0, min(0.95, feedback))
    src_len = len(samples)
    for i in range(len(out)):
        incoming = samples[i] if i < src_len else 0.0
        delayed = buffer[idx]
        buffer[idx] = incoming + delayed * feedback
        out[i] = incoming + delayed * mix_amount
        idx += 1
        if idx >= d:
            idx = 0
    return out


def apply_edge_fade(samples, fade_ms):
    fade_n = min(n_samples(fade_ms / 1000.0), max(1, len(samples) // 2))
    if fade_n <= 1:
        if samples:
            samples[0] = 0.0
            samples[-1] = 0.0
        return samples
    for i in range(fade_n):
        samples[i] *= i / fade_n
    last = len(samples) - 1
    for i in range(fade_n):
        samples[last - i] *= i / fade_n
    return samples


def render_layer(layer_name, params, recipe_seed, variation_index, cfg):
    var_cfg = dict(DEFAULT_VARIATION)
    if isinstance(cfg.get('variation'), dict):
        var_cfg.update(cfg['variation'])
    rng = Random(layer_seed(recipe_seed, layer_name, variation_index))

    detune = rng.uniform(-float(var_cfg['detune_cents']), float(var_cfg['detune_cents']))
    attack_factor = max(0.05, 1.0 + rng.uniform(-float(var_cfg['attack_jitter']), float(var_cfg['attack_jitter'])))
    decay_factor = max(0.05, 1.0 + rng.uniform(-float(var_cfg['decay_jitter']), float(var_cfg['decay_jitter'])))
    gain_jitter_db = rng.uniform(-float(var_cfg['gain_jitter_db']), float(var_cfg['gain_jitter_db']))
    pitch_mult = 2.0 ** (detune / 1200.0)

    is_loop = (layer_name == LOOP_LAYER)
    base_dur = float(params.get('dur', 0.2))
    if is_loop:
        loop_len = n_samples(base_dur)
        crossfade_ms = float(cfg.get('sustain_crossfade_ms', 30.0))
        fade_n = min(n_samples(crossfade_ms / 1000.0), max(1, loop_len // 3))
        total_n = loop_len + fade_n
        total_dur = total_n / SR
    else:
        loop_len = 0
        fade_n = 0
        total_n = n_samples(base_dur)
        total_dur = base_dur

    voice = str(params.get('voice', 'osc'))
    if voice == 'osc':
        samples = synth_osc(params, total_n, total_dur, rng, pitch_mult, attack_factor, decay_factor)
    elif voice == 'fm':
        samples = synth_fm(params, total_n, total_dur, rng, pitch_mult, attack_factor, decay_factor)
    elif voice == 'bell':
        samples = synth_bell(params, total_n, total_dur, rng, pitch_mult, attack_factor, decay_factor)
    elif voice == 'noise':
        samples = synth_noise(params, total_n, total_dur, rng, attack_factor, decay_factor)
    else:
        raise ValueError('Unknown voice: %s' % voice)

    apply_filters(samples, params)
    apply_drive(samples, float(params.get('drive', 1.0)))
    gain = float(params.get('gain', 0.8)) * (10.0 ** (gain_jitter_db / 20.0))
    if gain != 1.0:
        for i in range(len(samples)):
            samples[i] *= gain
    if bool(params.get('reverse', False)):
        samples.reverse()

    if is_loop:
        for i in range(fade_n):
            t = i / fade_n
            samples[i] = samples[loop_len + i] * (1.0 - t) + samples[i] * t
        samples = samples[:loop_len]
    else:
        samples = apply_echo(
            samples,
            float(params.get('echo_delay', 0.0) or 0.0),
            float(params.get('echo_feedback', 0.0) or 0.0),
            float(params.get('echo_mix', 0.0) or 0.0),
            float(params.get('echo_tail', 0.0) or 0.0),
        )
        apply_edge_fade(samples, float(cfg.get('fade_ms', 2.0)))

    target_peak = 10.0 ** (float(cfg.get('peak_dbfs', -1.0)) / 20.0)
    peak = 0.0
    for value in samples:
        magnitude = abs(value)
        if magnitude > peak:
            peak = magnitude
    if peak > 1e-12:
        scale = target_peak / peak
        for i in range(len(samples)):
            samples[i] *= scale

    max_int = int(math.floor(target_peak * 32767.0 + 1e-9))
    pcm = array('h')
    append = pcm.append
    for value in samples:
        q = int(round(value * 32767.0))
        if q > max_int:
            q = max_int
        elif q < -max_int:
            q = -max_int
        append(q)

    peak_int = 0
    energy = 0.0
    for q in pcm:
        aq = abs(q)
        if aq > peak_int:
            peak_int = aq
        energy += float(q) * float(q)
    rms_linear = math.sqrt(energy / max(1, len(pcm))) / 32768.0
    peak_dbfs = 20.0 * math.log10(peak_int / 32768.0) if peak_int > 0 else -120.0
    rms_dbfs = 20.0 * math.log10(rms_linear) if rms_linear > 0.0 else -120.0
    return pcm, {
        'peak_dbfs': round(peak_dbfs, 4),
        'rms': round(rms_linear, 6),
        'rms_dbfs': round(rms_dbfs, 4),
        'duration': round(len(pcm) / SR, 6),
        'loop': bool(is_loop),
    }


def write_wav(path, pcm):
    data = array('h', pcm)
    if sys.byteorder != 'little':
        data.byteswap()
    with wave.open(path, 'wb') as handle:
        handle.setnchannels(1)
        handle.setsampwidth(2)
        handle.setframerate(SR)
        handle.writeframes(data.tobytes())


def render_recipe(recipe_id, recipe, variations, cfg, out_dir):
    layer_names = recipe.get('layers')
    if not isinstance(layer_names, dict):
        raise ValueError('Recipe %s has no layers' % recipe_id)
    missing = [name for name in LAYER_NAMES if name not in layer_names]
    if missing:
        raise ValueError('Recipe %s is missing layers: %s' % (recipe_id, ', '.join(missing)))
    seed = int(recipe.get('seed', zlib.crc32(recipe_id.encode('utf-8')) & 0xffffffff))
    recipe_manifest = {
        'kind': str(recipe.get('kind', 'weapon')),
        'seed': seed,
        'layers': {},
    }
    for layer_name in LAYER_NAMES:
        params = merge_layer(recipe, layer_name, cfg.get('defaults'))
        layer_entry = {'loop': layer_name == LOOP_LAYER, 'variations': []}
        for k in range(variations):
            pcm, stats = render_layer(layer_name, params, seed, k, cfg)
            filename = '%s__%s__v%d.wav' % (recipe_id, layer_name, k)
            write_wav(os.path.join(out_dir, filename), pcm)
            entry = {'file': filename}
            entry.update(stats)
            layer_entry['variations'].append(entry)
        recipe_manifest['layers'][layer_name] = layer_entry
    return recipe_manifest


def compose(out_dir, recipe_filter=None, variations=None, recipe_path=None):
    here = os.path.dirname(os.path.abspath(__file__))
    if recipe_path is None:
        recipe_path = os.path.join(here, 'weapon_recipes.json')
    cfg = load_recipes(recipe_path)
    recipes = cfg.get('recipes', {})
    if not isinstance(recipes, dict) or not recipes:
        raise ValueError('No recipes in %s' % recipe_path)
    if recipe_filter:
        wanted = [part.strip() for part in recipe_filter.split(',') if part.strip()]
        unknown = [name for name in wanted if name not in recipes]
        if unknown:
            raise ValueError('Unknown recipe(s): %s' % ', '.join(unknown))
        selected = [name for name in recipes if name in wanted]
    else:
        selected = list(recipes.keys())
    if variations is None:
        variations = int(cfg.get('default_variations', 4))
    if variations < 1:
        raise ValueError('variations must be >= 1')
    os.makedirs(out_dir, exist_ok=True)

    manifest = {
        'version': 1,
        'sample_rate': SR,
        'bit_depth': 16,
        'channels': 1,
        'variations': variations,
        'layer_names': list(LAYER_NAMES),
        'recipes': {},
    }
    total_files = 0
    for recipe_id in selected:
        recipe_manifest = render_recipe(recipe_id, recipes[recipe_id], variations, cfg, out_dir)
        manifest['recipes'][recipe_id] = recipe_manifest
        total_files += variations * len(LAYER_NAMES)
        print('%-16s %d layers x %d variations' % (recipe_id, len(LAYER_NAMES), variations))
    manifest_path = os.path.join(out_dir, 'manifest.json')
    with open(manifest_path, 'w', encoding='utf-8', newline='\n') as handle:
        json.dump(manifest, handle, indent=2, sort_keys=True)
        handle.write('\n')
    print('%d recipes, %d wav files -> %s' % (len(selected), total_files, out_dir))
    return manifest


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument('--out', required=True, help='output folder for WAV files and manifest.json')
    parser.add_argument('--recipe', help='render one recipe id (or comma-separated ids)')
    parser.add_argument('--variations', type=int, default=None, help='variations per layer (default from recipes)')
    args = parser.parse_args(argv)
    try:
        compose(args.out, recipe_filter=args.recipe, variations=args.variations)
    except ValueError as exc:
        sys.exit(str(exc))


if __name__ == '__main__':
    main()

