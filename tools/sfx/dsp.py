"""Small synthesis toolkit for the Shotty Pew Pew 2 sound effects.

Everything works on float64 numpy arrays of mono samples at SR. Oscillators run
4x oversampled and are decimated with a polyphase filter, so saws and squares
stay clean instead of aliasing into harsh fizz. Noise takes an explicit
np.random.Generator, so a render is bit-for-bit repeatable.
"""
import numpy as np
from scipy import signal

SR = 44100
OS = 4  # oscillator oversampling factor

NOTE_INDEX = {'C': 0, 'D': 2, 'E': 4, 'F': 5, 'G': 7, 'A': 9, 'B': 11}


# --- time, pitch and envelopes -------------------------------------------------

def n_samples(dur):
    return max(1, int(round(dur * SR)))


def note(name):
    """'A4' -> 440.0. Accepts # and b."""
    semis = NOTE_INDEX[name[0].upper()]
    i = 1
    while i < len(name) and name[i] in '#b':
        semis += 1 if name[i] == '#' else -1
        i += 1
    midi = semis + 12 * (int(name[i:]) + 1)
    return 440.0 * 2.0 ** ((midi - 69) / 12.0)


def semis(f, st):
    return f * 2.0 ** (st / 12.0)


def exp_sweep(f0, f1, dur, curve=1.0):
    """Exponential glide f0 -> f1. curve > 1 moves fast early, < 1 late."""
    t = np.linspace(0.0, 1.0, n_samples(dur)) ** (1.0 / curve)
    return f0 * (f1 / f0) ** t


def const(value, dur):
    return np.full(n_samples(dur), float(value))


def env_exp(dur, decay, attack=0.002):
    """Short linear attack, then exponential decay (decay = time to -60 dB)."""
    n = n_samples(dur)
    t = np.arange(n) / SR
    env = np.exp(-6.9 * t / max(decay, 1e-4))
    a = max(1, int(attack * SR))
    env[:a] *= np.linspace(0.0, 1.0, a)
    return env


def adsr(dur, a, d, s, r):
    """Classic ADSR; the release starts at dur - r."""
    n = n_samples(dur)
    pts_t = [0.0, a, a + d, max(a + d, dur - r), dur]
    pts_v = [0.0, 1.0, s, s, 0.0]
    return np.interp(np.arange(n) / SR, pts_t, pts_v)


def swell(dur, power=3.0):
    """Reverse-decay ramp: rises slowly then slams to full (a 'suck-in')."""
    return np.linspace(0.0, 1.0, n_samples(dur)) ** power


def lfo(dur, rate, depth, phase=0.0):
    t = np.arange(n_samples(dur)) / SR
    return 1.0 + depth * np.sin(2 * np.pi * rate * t + phase)


# --- oscillators ---------------------------------------------------------------

def _upsample(freq):
    n = len(freq)
    return np.interp(np.arange(n * OS) / OS, np.arange(n), freq)


def osc(freq, shape='sine', pw=0.5, phase=0.0):
    """freq: Hz per sample (array) or a scalar plus implicit length via const()."""
    f = _upsample(np.asarray(freq, dtype=np.float64))
    ph = phase + np.cumsum(f) / (SR * OS)
    p = ph % 1.0
    if shape == 'sine':
        return np.sin(2 * np.pi * ph)[::OS]
    if shape == 'tri':
        x = 1.0 - 4.0 * np.abs(p - 0.5)
    elif shape == 'saw':
        x = 2.0 * p - 1.0
    elif shape == 'square':
        x = np.where(p < 0.5, 1.0, -1.0)
    elif shape == 'pulse':
        x = np.where(p < pw, 1.0, -1.0)
    else:
        raise ValueError(shape)
    return signal.resample_poly(x, 1, OS)[:len(freq)]


def supersaw(freq, voices=3, detune_cents=12.0, shape='saw'):
    """Detuned stack: wide and soft compared to one raw oscillator."""
    out = np.zeros(len(freq))
    for k in range(voices):
        c = 0.0 if voices == 1 else (k / (voices - 1) - 0.5) * 2.0 * detune_cents
        out += osc(freq * 2.0 ** (c / 1200.0), shape, phase=k * 0.37)
    return out / voices


def fm(freq, ratio, index):
    """Two-operator FM; index may be an envelope array."""
    f = np.asarray(freq, dtype=np.float64)
    mod = osc(f * ratio, 'sine') * index * f * ratio
    return osc(np.maximum(f + mod, 0.0), 'sine')


def bell(freq, dur, decay, partials=((1.0, 1.0), (2.0, 0.5), (3.01, 0.25), (4.2, 0.12)), shimmer=0.0):
    """Additive bell; higher partials decay faster. shimmer adds slow beating."""
    out = np.zeros(n_samples(dur))
    for i, (ratio, amp) in enumerate(partials):
        f = const(freq * ratio * (1.0 + shimmer * 0.003 * i), dur)
        out += osc(f, 'sine') * amp * env_exp(dur, decay / (1.0 + 0.6 * i), 0.001)
    return out


def noise(dur, rng, color='white'):
    x = rng.standard_normal(n_samples(dur)) * 0.35
    if color == 'pink':
        b, a = [0.049922035, -0.095993537, 0.050612699, -0.004408786], [1, -2.494956002, 2.017265875, -0.522189400]
        x = signal.lfilter(b, a, x) * 3.0
    elif color == 'brown':
        x = signal.lfilter([0.02], [1, -0.98], x) * 6.0
    return x


def crackle(dur, rng, density=200.0, decay=0.004):
    """Sparse random impulses with tiny decays: debris and embers."""
    n = n_samples(dur)
    x = np.zeros(n)
    hits = rng.random(n) < density / SR
    x[hits] = rng.uniform(-1.0, 1.0, hits.sum())
    k = env_exp(decay * 3, decay, 0.0)
    return signal.fftconvolve(x, k)[:n]


# --- filters ---------------------------------------------------------------------

def _sos(kind, f, order=2, q=None):
    nyq = SR / 2
    if kind == 'band':
        lo, hi = f
        return signal.butter(order, [lo / nyq, min(hi / nyq, 0.99)], 'bandpass', output='sos')
    return signal.butter(order, min(f / nyq, 0.99), 'lowpass' if kind == 'low' else 'highpass', output='sos')


def lowpass(x, f, order=2):
    return signal.sosfilt(_sos('low', f, order), x)


def highpass(x, f, order=2):
    return signal.sosfilt(_sos('high', f, order), x)


def bandpass(x, lo, hi, order=2):
    return signal.sosfilt(_sos('band', (lo, hi), order), x)


def svf(x, cutoff, q=0.707, mode='low'):
    """Topology-preserving state-variable filter with a per-sample cutoff
    (Zavalishin): stays stable and click-free under fast sweeps."""
    n = len(x)
    fc = np.clip(np.broadcast_to(np.asarray(cutoff, dtype=np.float64), (n,)), 20.0, SR * 0.45)
    g = np.tan(np.pi * fc / SR)
    r = 1.0 / (2.0 * q)
    h = 1.0 / (1.0 + 2.0 * r * g + g * g)
    k = 2.0 * r
    out = np.empty(n)
    s1 = s2 = 0.0
    sel = {'low': 0, 'band': 1, 'high': 2}[mode]
    xs, gs, hs = x.tolist(), g.tolist(), h.tolist()
    for i in range(n):
        gi = gs[i]
        hp = (xs[i] - (k + gi) * s1 - s2) * hs[i]
        v1 = gi * hp
        bp = v1 + s1
        s1 = bp + v1
        v2 = gi * bp
        lp = v2 + s2
        s2 = lp + v2
        out[i] = lp if sel == 0 else (bp if sel == 1 else hp)
    return out


# --- colour and space ------------------------------------------------------------

def saturate(x, drive=2.0):
    """tanh drive, gain-compensated so quiet parts keep their level."""
    return np.tanh(x * drive) / np.tanh(drive)


def bitcrush(x, bits=8, hold=2):
    """Sample-and-hold plus quantisation: retro grit. Lowpass afterwards."""
    y = np.repeat(x[::hold], hold)[:len(x)]
    q = 2.0 ** (bits - 1)
    return np.round(y * q) / q


def echo(x, delay, feedback=0.35, mix=0.3, damp=4000.0, tail=0.4):
    """Feedback delay with a damped repeat path."""
    d = max(1, int(delay * SR))
    y = np.concatenate([x, np.zeros(n_samples(tail))])
    a = np.zeros(d + 1)
    a[0], a[d] = 1.0, -feedback
    wet = signal.lfilter([0.0] * d + [1.0], a, lowpass(y, damp))
    return y + wet * mix


def reverb(x, size=1.0, decay=1.2, mix=0.25, damp=5000.0, predelay=0.01):
    """Schroeder room: four parallel combs into two allpasses."""
    tail = n_samples(decay)
    y = np.concatenate([x, np.zeros(tail)])
    src = lowpass(np.concatenate([np.zeros(n_samples(predelay)), y])[:len(y)], damp)
    wet = np.zeros(len(y))
    for ms in (29.7, 37.1, 41.1, 43.7):
        d = int(ms * size * SR / 1000.0)
        g = 10.0 ** (-3.0 * d / (decay * SR))
        a = np.zeros(d + 1)
        a[0], a[d] = 1.0, -g
        wet += signal.lfilter([1.0], a, src)
    for ms, g in ((5.0, 0.7), (1.7, 0.7)):
        d = int(ms * SR / 1000.0)
        b = np.zeros(d + 1)
        a = np.zeros(d + 1)
        b[0], b[d] = -g, 1.0
        a[0], a[d] = 1.0, -g
        wet = signal.lfilter(b, a, wet)
    return y + highpass(wet, 120.0) * mix * 0.25


# --- layering and mastering ------------------------------------------------------

def mix(*layers):
    """layers: (signal, gain) or (signal, gain, start_seconds)."""
    end = 0
    for layer in layers:
        start = n_samples(layer[2]) if len(layer) > 2 else 0
        end = max(end, start + len(layer[0]))
    out = np.zeros(end)
    for layer in layers:
        start = n_samples(layer[2]) if len(layer) > 2 else 0
        out[start:start + len(layer[0])] += layer[0] * layer[1]
    return out


def seq(notes, voice):
    """notes: (start_s, freq, dur_s, gain); voice(freq, dur) -> signal."""
    return mix(*[(voice(f, d), g, s) for s, f, d, g in notes])


def loudness_db(x, window=0.03):
    """Peak short-term RMS of a roughly K-weighted copy: how loud the loudest
    30 ms sounds. Sub rumble counts less and presence counts more, so a boom
    and a blip at the same target feel equally loud."""
    x = highpass(x, 70.0)
    x = x + 0.58 * highpass(x, 1500.0, 1)
    w = n_samples(window)
    if len(x) <= w:
        return 20 * np.log10(np.sqrt(np.mean(x * x)) + 1e-12)
    power = np.convolve(x * x, np.ones(w) / w, mode='valid')
    return 10 * np.log10(power.max() + 1e-12)


def soft_limit(x, ceiling=0.89, knee=0.7):
    """Transparent below knee*ceiling, tanh-rounded above it."""
    k = knee * ceiling
    a = np.abs(x)
    over = a > k
    y = x.copy()
    y[over] = np.sign(x[over]) * (k + (ceiling - k) * np.tanh((a[over] - k) / (ceiling - k)))
    return y


def master(x, target_db, fade=0.012, floor_db=-60.0):
    """DC/rumble cut, loudness match, soft limit, trim what falls below
    floor_db, fade the tail."""
    x = highpass(np.asarray(x, dtype=np.float64), 25.0)
    x *= 10.0 ** ((target_db - loudness_db(x)) / 20.0)
    x = soft_limit(x)
    thresh = 10.0 ** (floor_db / 20.0)
    idx = np.nonzero(np.abs(x) > thresh)[0]
    if len(idx) == 0:
        return np.zeros(n_samples(0.01))
    x = x[idx[0]:idx[-1] + 1]
    f = min(n_samples(fade), len(x) // 2)
    x[-f:] *= np.cos(np.linspace(0.0, np.pi / 2, f)) ** 2
    a = min(n_samples(0.0005), len(x) // 4)
    x[:a] *= np.linspace(0.0, 1.0, a)
    return x
