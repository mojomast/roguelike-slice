#!/usr/bin/env python3
"""Offline modular weapon audio composer (WI-AUDIO-PROD, Program E).

Reads tools/sfx/weapon_recipes.json and renders modular weapon layers as 16-bit
mono 44.1 kHz WAV files named `<recipe>__<layer>__v<k>.wav` (1-based labels).
Every layer is editable data (voice, oscillator/noise/filter/envelope/pitch
motion, saturation, echo, gain) and every variation is seeded from the recipe
seed so output is byte-identical across runs.

Production layers are level-matched to editable RMS targets and peak-limited
under the configured ceiling (instead of peak-only normalisation), which keeps
sustain loops balanced with attack/body layers and leaves mix headroom.

Standard library only (no numpy/scipy) so it runs in any Python 3 environment.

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
    'evolution', 'synergy',
)

LOOP_LAYER = 'charge_sustain'

DEFAULT_LAYER = {
    'voice': 'osc', 'wave': 'sine', 'freq': 440.0, 'freq_end': None,
    'pitch_curve': 1.0, 'pw': 0.5, 'ratio': 1.5, 'ratio_end': None,
    'index': 1.5, 'index_end': None,
    'partials': [[1.0, 1.0], [2.0, 0.35], [3.01, 0.18]], 'shimmer': 0.0,
    'noise_color': 'white', 'dur': 0.2, 'env': 'exp', 'attack': 0.002,
    'decay': 0.15, 'a': 0.005, 'd': 0.08, 's': 0.65, 'r': 0.08,
    'swell_power': 2.0, 'lfo_rate': 0.0, 'lfo_depth': 0.0,
    'lfo_wave': 'sine', 'lfo_duty': 0.5, 'lfo_phase': 0.0,
    'hp': 25.0, 'lp': 12000.0, 'bp': None, 'drive': 1.0, 'reverse': False,
    'echo_delay': 0.0, 'echo_feedback': 0.0, 'echo_mix': 0.0, 'echo_tail': 0.0,
    'ring_hz': 0.0, 'ring_mix': 0.0,
    'unison': 3, 'detune_cents': 10.0,
    'damping': 0.99, 'pluck_brightness': 0.5,
    'formants': [[500.0, 4.0, 1.0]], 'formant_wave': 'saw',
    'density': 90.0, 'sizzle': 0.0, 'resonance': 3.0, 'sweep_mode': 'band',
    'note_ratios': [1.0, 1.25, 1.5, 2.0], 'step_s': 0.06,
    'note_len': 0.14, 'note_decay': 0.1, 'note_wave': 'sine',
    'note_ratio': 1.5, 'note_index': 1.5,
    'target_rms_dbfs': None,
    'gain': 0.8,
}

DEFAULT_VARIATION = {
    'detune_cents': 6.0, 'attack_jitter': 0.12,
    'decay_jitter': 0.08, 'gain_jitter_db': 0.8,
}

DEFAULT_LOUDNESS = {
    'metric': 'loudest_30ms_rms_dbfs',
    'tolerance_db': 1.5,
    'sustain_balance_tolerance_db': 1.5,
    'peak_dbfs': -1.0,
    'limiter_release_ms': 40.0,
    'targets': {
        'attack': -17.0, 'body': -17.5, 'element': -19.5, 'accent': -20.5,
        'charge_start': -18.0, 'charge_sustain': -17.5, 'charge_threshold': -18.0,
        'release': -15.5, 'impact': -17.0, 'tail': -23.0, 'reflect': -17.5,
        'overload': -14.5, 'evolution': -16.0, 'synergy': -17.5,
    },
}


def n_samples(dur):
    return max(1, int(round(dur * SR)))


def load_recipes(path):
    with open(path, 'r', encoding='utf-8') as handle:
        return json.load(handle)


def resolve_recipe_id(cfg, name):
    """Resolve a declarative alias (for example archetype_<id>) to recipe id."""
    aliases = cfg.get('aliases', {}) if isinstance(cfg, dict) else {}
    if name in aliases:
        name = aliases[name]
    return name


def recipe_layers(recipe):
    layers = recipe.get('layers')
    if not isinstance(layers, dict) or not layers:
        raise ValueError('Recipe has no layers')
    unknown = [name for name in layers if name not in LAYER_NAMES]
    if unknown:
        raise ValueError('Unknown layer name(s): %s' % ', '.join(unknown))
    return [name for name in LAYER_NAMES if name in layers]


def merge_layer(recipe, layer_name, global_defaults):
    if layer_name not in recipe.get('layers', {}):
        raise ValueError('Recipe has no layer %s' % layer_name)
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


def lfo_factor(params, t):
    depth = float(params.get('lfo_depth', 0.0))
    if depth == 0.0:
        return 1.0
    rate = float(params.get('lfo_rate', 0.0))
    if rate <= 0.0:
        return 1.0
    wave = str(params.get('lfo_wave', 'sine'))
    phase = (float(params.get('lfo_phase', 0.0)) + rate * t) % 1.0
    if wave == 'gate':
        duty = max(0.01, min(0.99, float(params.get('lfo_duty', 0.5))))
        return 1.0 if phase < duty else max(0.0, 1.0 - min(1.0, abs(depth)))
    if wave == 'square':
        value = 1.0 if phase < 0.5 else -1.0
    elif wave == 'tri':
        value = 1.0 - 4.0 * abs(phase - 0.5)
    elif wave == 'saw':
        value = 2.0 * phase - 1.0
    else:
        value = math.sin(TAU * phase)
    return max(0.0, 1.0 + depth * value)


def make_envelope(params, n, total_dur, attack_factor, decay_factor):
    kind = str(params.get('env', 'exp'))
    attack = max(0.0, float(params.get('attack', 0.002)) * attack_factor)
    decay = max(1e-4, float(params.get('decay', 0.15)) * decay_factor)
    env = [0.0] * n
    sin = math.sin

    if kind == 'flat':
        for i in range(n):
            env[i] = lfo_factor(params, i / SR)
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
            env[i] = value * lfo_factor(params, t)
        return env

    if kind == 'swell':
        power = max(0.05, float(params.get('swell_power', 2.0)))
        denom = max(1, n - 1)
        for i in range(n):
            value = (i / denom) ** power
            env[i] = value * lfo_factor(params, i / SR)
        return env

    att_n = max(1, int(round(attack * SR)))
    for i in range(n):
        t = i / SR
        value = math.exp(-6.9 * t / decay)
        if i < att_n:
            value *= i / att_n
        env[i] = value * lfo_factor(params, t)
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


def _osc_sample(shape, phase, pw):
    if shape == 'sine':
        return math.sin(TAU * phase)
    if shape == 'tri':
        return 1.0 - 4.0 * abs(phase - 0.5)
    if shape == 'saw':
        return 2.0 * phase - 1.0
    if shape == 'square':
        return 1.0 if phase < 0.5 else -1.0
    if shape == 'pulse':
        return 1.0 if phase < pw else -1.0
    raise ValueError('Unknown oscillator wave: %s' % shape)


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
    floor = math.floor
    for i in range(n):
        phase += freqs[i] / SR
        if phase >= 1.0:
            phase -= floor(phase)
        out[i] = _osc_sample(shape, phase, pw) * env[i]
    return out


def synth_fm(params, n, total_dur, rng, pitch_mult, attack_factor, decay_factor):
    f0 = float(params['freq']) * pitch_mult
    f1_raw = params.get('freq_end')
    f1 = (float(f1_raw) if f1_raw is not None else float(params['freq'])) * pitch_mult
    freqs = sweep_freqs(f0, f1, n, float(params.get('pitch_curve', 1.0)))
    ratio = float(params.get('ratio', 1.5))
    ratio_end_raw = params.get('ratio_end')
    ratio_end = float(ratio_end_raw) if ratio_end_raw is not None else ratio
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
        frac = i / denom
        idx = idx0 + (idx1 - idx0) * frac
        mod = sin(TAU * mod_phase) * idx
        inst = freqs[i] * (1.0 + ratio * mod)
        if inst < 0.0:
            inst = 0.0
        carrier += inst / SR
        mod_phase += freqs[i] * (ratio + (ratio_end - ratio) * frac) / SR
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


def _noise_value(color, rng, state):
    rand = rng.random
    if color == 'white':
        return rand() * 2.0 - 1.0
    if color == 'pink':
        white = rand() * 2.0 - 1.0
        state[0] += 0.08 * (white - state[0])
        state[1] += 0.02 * (white - state[1])
        return 0.5 * white + 1.2 * state[0] + 2.5 * state[1]
    if color == 'brown':
        white = rand() * 2.0 - 1.0
        state[0] += 0.02 * (white - state[0])
        state[1] += 0.004 * (white - state[1])
        return 5.0 * state[0] + 12.0 * state[1]
    raise ValueError('Unknown noise colour: %s' % color)


def synth_noise(params, n, total_dur, rng, attack_factor, decay_factor):
    color = str(params.get('noise_color', 'white'))
    env = make_envelope(params, n, total_dur, attack_factor, decay_factor)
    state = [0.0, 0.0]
    out = [0.0] * n
    for i in range(n):
        out[i] = _noise_value(color, rng, state) * env[i]
    return out


def synth_pluck(params, n, total_dur, rng, pitch_mult, attack_factor, decay_factor):
    freq = max(20.0, float(params['freq']) * pitch_mult)
    delay = max(2, int(round(SR / freq)))
    brightness = max(0.0, min(1.0, float(params.get('pluck_brightness', 0.5))))
    coeff = 0.05 + 0.9 * brightness
    buf = [0.0] * delay
    state = 0.0
    # Tonal excitation plus a bounded noise component keeps identity stable
    # across variations while still giving an organic plucked transient.
    for i in range(delay):
        phase = i / delay
        tone = 1.0 - 4.0 * abs(phase - 0.5)
        white = rng.random() * 2.0 - 1.0
        state += coeff * (white - state)
        buf[i] = tone * (0.55 + 0.45 * brightness) + 0.22 * state
    env = make_envelope(params, n, total_dur, attack_factor, decay_factor)
    damping = max(0.5, min(0.9999, float(params.get('damping', 0.99))))
    out = [0.0] * n
    idx = 0
    for i in range(n):
        value = buf[idx]
        nxt = idx + 1
        if nxt >= delay:
            nxt = 0
        buf[idx] = damping * 0.5 * (value + buf[nxt])
        idx = nxt
        out[i] = value * env[i]
    return out


def synth_stack(params, n, total_dur, rng, pitch_mult, attack_factor, decay_factor):
    f0 = float(params['freq']) * pitch_mult
    f1_raw = params.get('freq_end')
    f1 = (float(f1_raw) if f1_raw is not None else float(params['freq'])) * pitch_mult
    freqs = sweep_freqs(f0, f1, n, float(params.get('pitch_curve', 1.0)))
    shape = str(params.get('wave', 'saw'))
    pw = float(params.get('pw', 0.5))
    unison = max(1, min(8, int(params.get('unison', 3))))
    cents = float(params.get('detune_cents', 10.0))
    env = make_envelope(params, n, total_dur, attack_factor, decay_factor)
    # Deterministic phase spread keeps detuned-choir identity stable while the
    # seeded detune and envelope jitter still create bounded variation.
    phases = [((j * 0.38196601125) + 0.11) % 1.0 for j in range(unison)]
    ratios = [2.0 ** ((((j / max(1, unison - 1)) * 2.0 - 1.0) * cents) / 1200.0) if unison > 1 else 1.0
              for j in range(unison)]
    out = [0.0] * n
    floor = math.floor
    norm = 1.0 / unison
    for i in range(n):
        step = freqs[i] / SR
        acc = 0.0
        for j in range(unison):
            ph = phases[j] + step * ratios[j]
            if ph >= 1.0:
                ph -= floor(ph)
            phases[j] = ph
            acc += _osc_sample(shape, ph, pw)
        out[i] = acc * norm * env[i]
    return out


def synth_formant(params, n, total_dur, rng, pitch_mult, attack_factor, decay_factor):
    f0 = float(params['freq']) * pitch_mult
    f1_raw = params.get('freq_end')
    f1 = (float(f1_raw) if f1_raw is not None else float(params['freq'])) * pitch_mult
    freqs = sweep_freqs(f0, f1, n, float(params.get('pitch_curve', 1.0)))
    shape = str(params.get('formant_wave', params.get('wave', 'saw')))
    pw = float(params.get('pw', 0.5))
    env = make_envelope(params, n, total_dur, attack_factor, decay_factor)
    formants = params.get('formants') or [[500.0, 4.0, 1.0]]
    count = len(formants)
    fcoeffs = []
    damps = []
    gains = []
    for entry in formants:
        fc = max(40.0, min(SR * 0.15, float(entry[0])))
        q = max(0.5, float(entry[1]))
        fcoeffs.append(2.0 * math.sin(math.pi * fc / SR))
        damps.append(1.0 / q)
        gains.append(float(entry[2]) if len(entry) > 2 else 1.0)
    lows = [0.0] * count
    bands = [0.0] * count
    out = [0.0] * n
    phase = rng.random()
    floor = math.floor
    for i in range(n):
        phase += freqs[i] / SR
        if phase >= 1.0:
            phase -= floor(phase)
        src = _osc_sample(shape, phase, pw)
        acc = 0.0
        for j in range(count):
            f = fcoeffs[j]
            low = lows[j] + f * bands[j]
            high = src - low - damps[j] * bands[j]
            band = bands[j] + f * high
            lows[j] = low
            bands[j] = band
            acc += band * gains[j]
        out[i] = acc * env[i]
    return out


def _svf_sweep(samples, fc_values, mode, q):
    low = 0.0
    band = 0.0
    damp = 1.0 / max(0.5, q)
    out = [0.0] * len(samples)
    limit = SR * 0.15
    for i, value in enumerate(samples):
        fc = max(20.0, min(limit, fc_values[i]))
        f = 2.0 * math.sin(math.pi * fc / SR)
        low += f * band
        high = value - low - damp * band
        band += f * high
        if mode == 'low':
            out[i] = low
        elif mode == 'high':
            out[i] = high
        elif mode == 'notch':
            out[i] = low + high
        else:
            out[i] = band
    return out


def synth_sweep_noise(params, n, total_dur, rng, attack_factor, decay_factor):
    color = str(params.get('noise_color', 'white'))
    f0 = float(params.get('freq', 800.0))
    f1_raw = params.get('freq_end')
    f1 = float(f1_raw) if f1_raw is not None else f0
    freqs = sweep_freqs(f0, f1, n, float(params.get('pitch_curve', 1.0)))
    state = [0.0, 0.0]
    raw = [0.0] * n
    for i in range(n):
        raw[i] = _noise_value(color, rng, state)
    filtered = _svf_sweep(raw, freqs, str(params.get('sweep_mode', 'band')),
                          float(params.get('resonance', 3.0)))
    env = make_envelope(params, n, total_dur, attack_factor, decay_factor)
    return [filtered[i] * env[i] for i in range(n)]


def synth_spark(params, n, total_dur, rng, attack_factor, decay_factor):
    density = max(0.0, float(params.get('density', 90.0)))
    sizzle = max(0.0, float(params.get('sizzle', 0.0)))
    prob = min(1.0, density / SR)
    raw = [0.0] * n
    for i in range(n):
        value = 0.0
        if rng.random() < prob:
            value = (rng.random() * 2.0 - 1.0) * (0.4 + 0.6 * rng.random())
        if sizzle > 0.0:
            value += sizzle * (rng.random() * 2.0 - 1.0) * 0.35
        raw[i] = value
    f0 = float(params.get('freq', 2400.0))
    f1_raw = params.get('freq_end')
    f1 = float(f1_raw) if f1_raw is not None else f0
    freqs = sweep_freqs(f0, f1, n, float(params.get('pitch_curve', 1.0)))
    filtered = _svf_sweep(raw, freqs, str(params.get('sweep_mode', 'band')),
                          float(params.get('resonance', 3.0)))
    env = make_envelope(params, n, total_dur, attack_factor, decay_factor)
    return [filtered[i] * env[i] for i in range(n)]


def synth_arp(params, n, total_dur, rng, pitch_mult, attack_factor, decay_factor):
    base = float(params.get('freq', 440.0)) * pitch_mult
    ratios = params.get('note_ratios') or [1.0, 1.25, 1.5, 2.0]
    step_s = max(0.005, float(params.get('step_s', 0.06)))
    step_n = max(1, int(round(step_s * SR)))
    note_len_n = max(1, int(round(float(params.get('note_len', max(step_s * 2.0, 0.08))) * SR)))
    note_decay = max(1e-4, float(params.get('note_decay', 0.1)) * decay_factor)
    wave = str(params.get('note_wave', 'sine'))
    pw = float(params.get('pw', 0.5))
    f_ratio = float(params.get('note_ratio', params.get('ratio', 1.5)))
    f_index = float(params.get('note_index', params.get('index', 1.5)))
    partials = params.get('partials') or [[1.0, 1.0], [2.0, 0.35], [3.01, 0.18]]
    out = [0.0] * n
    sin = math.sin
    floor = math.floor
    count = len(ratios)
    for k in range(count * 2):
        start = k * step_n
        if start >= n or k >= count:
            break
        freq = base * float(ratios[k])
        local_n = min(note_len_n, n - start)
        phase = rng.random()
        mod_phase = rng.random()
        partial_phases = [(phase + j * 0.29) % 1.0 for j in range(len(partials))]
        att_n = max(1, int(round(0.0015 * SR)))
        for j in range(local_n):
            t = j / SR
            value = math.exp(-6.9 * t / note_decay)
            if j < att_n:
                value *= j / att_n
            if wave == 'bell':
                acc = 0.0
                for p_idx, partial in enumerate(partials):
                    ph = partial_phases[p_idx] + freq * float(partial[0]) / SR
                    if ph >= 1.0:
                        ph -= floor(ph)
                    partial_phases[p_idx] = ph
                    acc += float(partial[1]) * sin(TAU * ph)
                sample = acc
            elif wave == 'fm':
                mod = sin(TAU * mod_phase) * f_index
                inst = max(0.0, freq * (1.0 + f_ratio * mod))
                phase += inst / SR
                mod_phase += freq * f_ratio / SR
                if phase >= 1.0:
                    phase -= floor(phase)
                if mod_phase >= 1.0:
                    mod_phase -= floor(mod_phase)
                sample = sin(TAU * phase)
            else:
                phase += freq / SR
                if phase >= 1.0:
                    phase -= floor(phase)
                sample = _osc_sample(wave, phase, pw)
            out[start + j] += sample * value
    env = make_envelope(params, n, total_dur, attack_factor, decay_factor)
    return [out[i] * env[i] for i in range(n)]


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


def apply_ring(samples, hz, mix_amount):
    if hz <= 0.0 or mix_amount <= 0.0:
        return samples
    mix = max(0.0, min(1.0, mix_amount))
    dry = 1.0 - mix
    for i in range(len(samples)):
        samples[i] *= dry + mix * math.sin(TAU * hz * (i / SR) + 1.5707963267948966)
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


def limit_peak(samples, ceiling_linear, release_ms=40.0):
    """Deterministic instant-attack/release peak limiter; output never exceeds ceiling."""
    if not samples:
        return [], {'limited_samples': 0, 'max_reduction_db': 0.0, 'peak_linear': 0.0}
    ceiling = max(1e-9, float(ceiling_linear))
    release_s = max(0.001, float(release_ms) / 1000.0)
    alpha = 1.0 - math.exp(-1.0 / (release_s * SR))
    gain = 1.0
    min_gain = 1.0
    limited = 0
    out = [0.0] * len(samples)
    for i, sample in enumerate(samples):
        magnitude = abs(sample)
        needed = ceiling / magnitude if magnitude > ceiling else 1.0
        if needed < gain:
            gain = needed
            limited += 1
        elif gain < 1.0:
            gain += (1.0 - gain) * alpha
            if gain > needed:
                gain = needed
        if gain < 0.999999:
            limited += 1
        if gain < min_gain:
            min_gain = gain
        value = sample * gain
        if value > ceiling:
            value = ceiling
        elif value < -ceiling:
            value = -ceiling
        out[i] = value
    peak = max(abs(v) for v in out)
    reduction_db = 20.0 * math.log10(max(min_gain, 1e-12))
    return out, {
        'limited_samples': limited,
        'max_reduction_db': round(reduction_db, 4),
        'peak_linear': peak,
    }


def master_bus(samples, ceiling_dbfs=-1.0, release_ms=40.0):
    """Reference SFX-bus headroom stage (peak ceiling + limiter)."""
    ceiling = 10.0 ** (float(ceiling_dbfs) / 20.0)
    out, stats = limit_peak(samples, ceiling, release_ms)
    stats['ceiling_linear'] = ceiling
    stats['peak_dbfs'] = round(20.0 * math.log10(max(stats['peak_linear'], 1e-12)), 4)
    return out, stats


def loudness_target_dbfs(layer_name, params, cfg):
    explicit = params.get('target_loudness_dbfs', params.get('target_rms_dbfs'))
    if explicit is not None:
        return float(explicit)
    loud = cfg.get('loudness', {}) if isinstance(cfg, dict) else {}
    targets = loud.get('targets', {}) if isinstance(loud, dict) else {}
    if layer_name in targets:
        return float(targets[layer_name])
    fallback = DEFAULT_LOUDNESS['targets'].get(layer_name, -18.0)
    return float(fallback)


def loudness_rms(samples, window_s=0.03):
    """Short-term loudness proxy: RMS of the loudest 30 ms window."""
    n = len(samples)
    if n <= 0:
        return 0.0
    window = max(1, min(n, int(round(window_s * SR))))
    energy = 0.0
    for i in range(window):
        value = samples[i]
        energy += value * value
    best = energy
    for i in range(window, n):
        value = samples[i]
        old = samples[i - window]
        energy += value * value - old * old
        if energy > best:
            best = energy
    return math.sqrt(max(0.0, best) / window)


def master_to_loudness(samples, target_loudness_dbfs, ceiling_linear, release_ms):
    if not samples:
        return samples, 0.0, 0.0
    loud0 = loudness_rms(samples)
    if loud0 <= 1e-12:
        return samples, 0.0, 0.0
    target = 10.0 ** (float(target_loudness_dbfs) / 20.0)
    gain = target / loud0
    best = None
    best_err = 1e30
    best_reduction = 0.0
    for _ in range(4):
        scaled = [value * gain for value in samples]
        peak = max(abs(v) for v in scaled)
        if peak <= ceiling_linear:
            loud = loudness_rms(scaled)
            err = 20.0 * math.log10(max(loud, 1e-12) / target)
            best = scaled
            best_err = abs(err)
            best_reduction = 0.0
            break
        limited, stats = limit_peak(scaled, ceiling_linear, release_ms)
        loud = loudness_rms(limited)
        err_db = 20.0 * math.log10(max(loud, 1e-12) / target)
        if abs(err_db) < best_err:
            best = limited
            best_err = abs(err_db)
            best_reduction = stats['max_reduction_db']
        if abs(err_db) <= 0.08:
            break
        gain *= 10.0 ** (-err_db / 20.0)
        if gain > 1e6:
            break
    return best, best_err, best_reduction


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
    elif voice == 'pluck':
        samples = synth_pluck(params, total_n, total_dur, rng, pitch_mult, attack_factor, decay_factor)
    elif voice == 'stack':
        samples = synth_stack(params, total_n, total_dur, rng, pitch_mult, attack_factor, decay_factor)
    elif voice == 'formant':
        samples = synth_formant(params, total_n, total_dur, rng, pitch_mult, attack_factor, decay_factor)
    elif voice == 'sweep_noise':
        samples = synth_sweep_noise(params, total_n, total_dur, rng, attack_factor, decay_factor)
    elif voice == 'spark':
        samples = synth_spark(params, total_n, total_dur, rng, attack_factor, decay_factor)
    elif voice == 'arp':
        samples = synth_arp(params, total_n, total_dur, rng, pitch_mult, attack_factor, decay_factor)
    else:
        raise ValueError('Unknown voice: %s' % voice)

    apply_ring(samples, float(params.get('ring_hz', 0.0) or 0.0),
               float(params.get('ring_mix', 0.0) or 0.0))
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

    loud = cfg.get('loudness', {}) if isinstance(cfg, dict) else {}
    peak_dbfs = float(loud.get('peak_dbfs', cfg.get('peak_dbfs', -1.0)))
    release_ms = float(loud.get('limiter_release_ms', 40.0))
    target_loudness_dbfs = loudness_target_dbfs(layer_name, params, cfg)
    max_int = int(math.floor((10.0 ** (peak_dbfs / 20.0)) * 32767.0 + 1e-9))
    ceiling_linear = max_int / 32768.0

    samples, loudness_error_db, limiter_reduction_db = master_to_loudness(
        samples, target_loudness_dbfs, ceiling_linear, release_ms)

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
    peak_linear = peak_int / 32768.0
    peak_out = 20.0 * math.log10(peak_linear) if peak_linear > 0.0 else -120.0
    rms_linear_db = 20.0 * math.log10(rms_linear) if rms_linear > 0.0 else -120.0
    final_floats = [q / 32768.0 for q in pcm]
    loudness_linear = loudness_rms(final_floats)
    loudness_db = 20.0 * math.log10(loudness_linear) if loudness_linear > 0.0 else -120.0
    return pcm, {
        'peak_dbfs': round(peak_out, 4),
        'rms': round(rms_linear, 6),
        'rms_dbfs': round(rms_linear_db, 4),
        'loudness_dbfs': round(loudness_db, 4),
        'target_loudness_dbfs': round(target_loudness_dbfs, 3),
        'loudness_error_db': round(loudness_db - target_loudness_dbfs, 4),
        'duration': round(len(pcm) / SR, 6),
        'loop': bool(is_loop),
        'limiter_reduction_db': round(float(limiter_reduction_db), 4),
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
    layers = recipe.get('layers')
    if not isinstance(layers, dict):
        raise ValueError('Recipe %s has no layers' % recipe_id)
    kind = str(recipe.get('kind', 'weapon'))
    if kind == 'weapon':
        missing = [name for name in LAYER_NAMES if name not in layers]
        if missing:
            raise ValueError('Recipe %s is missing layers: %s' % (recipe_id, ', '.join(missing)))
    names = recipe_layers(recipe)
    seed = int(recipe.get('seed', zlib.crc32(recipe_id.encode('utf-8')) & 0xffffffff))
    recipe_manifest = {
        'kind': kind,
        'seed': seed,
        'layers': {},
    }
    for layer_name in names:
        params = merge_layer(recipe, layer_name, cfg.get('defaults'))
        layer_entry = {'loop': layer_name == LOOP_LAYER, 'variations': []}
        for k in range(variations):
            label = k + 1
            pcm, stats = render_layer(layer_name, params, seed, k, cfg)
            filename = '%s__%s__v%d.wav' % (recipe_id, layer_name, label)
            write_wav(os.path.join(out_dir, filename), pcm)
            entry = {'file': filename, 'variation': label}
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
        resolved = []
        unknown = []
        for name in wanted:
            target = resolve_recipe_id(cfg, name)
            if target not in recipes:
                unknown.append(name)
            else:
                resolved.append(target)
        if unknown:
            raise ValueError('Unknown recipe(s): %s' % ', '.join(unknown))
        selected = [name for name in recipes if name in resolved]
    else:
        selected = list(recipes.keys())
    if variations is None:
        variations = int(cfg.get('default_variations', 2))
    if variations < 1:
        raise ValueError('variations must be >= 1')
    os.makedirs(out_dir, exist_ok=True)

    manifest = {
        'version': 2,
        'sample_rate': SR,
        'bit_depth': 16,
        'channels': 1,
        'variations': variations,
        'variation_labels': 'v1-based',
        'layer_names': list(LAYER_NAMES),
        'loop_layer': LOOP_LAYER,
        'aliases': cfg.get('aliases', {}),
        'loudness': cfg.get('loudness', DEFAULT_LOUDNESS),
        'variation_contract': cfg.get('variation_contract', {}),
        'recipes': {},
    }
    total_files = 0
    for recipe_id in selected:
        recipe_manifest = render_recipe(recipe_id, recipes[recipe_id], variations, cfg, out_dir)
        manifest['recipes'][recipe_id] = recipe_manifest
        total_files += variations * len(recipe_manifest['layers'])
        print('%-24s %d layers x %d variations' % (recipe_id, len(recipe_manifest['layers']), variations))
    manifest_path = os.path.join(out_dir, 'manifest.json')
    with open(manifest_path, 'w', encoding='utf-8', newline='\n') as handle:
        json.dump(manifest, handle, indent=2, sort_keys=True)
        handle.write('\n')
    print('%d recipes, %d wav files -> %s' % (len(selected), total_files, out_dir))
    return manifest


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument('--out', required=True, help='output folder for WAV files and manifest.json')
    parser.add_argument('--recipe', help='render one recipe id or alias (or comma-separated ids)')
    parser.add_argument('--variations', type=int, default=None, help='variations per layer (default from recipes)')
    args = parser.parse_args(argv)
    try:
        compose(args.out, recipe_filter=args.recipe, variations=args.variations)
    except ValueError as exc:
        sys.exit(str(exc))


if __name__ == '__main__':
    main()
