#!/usr/bin/env python3
"""Level 1 boss loop: "Neon Reef" boss theme (neon synthwave, original).

The cue is written as data with the same helpers as tools/music/capsule_score.py
(imported, never modified). The external chip renderer is not available here, so the OGG is
rendered offline with the repo's own SFX synthesis toolkit tools/sfx/dsp.py:
chip-style voices (pulse, supersaw, triangle, noise drums), mixed to stereo,
rendered as two identical passes so tails ring into the loop start, cut to
exactly bars x 4 beats, seam-folded over 20 ms, loudness-matched to about
-15 LUFS and encoded as 44.1 kHz stereo Vorbis (libvorbis q5).

    python3 tools/music/boss_l1_score.py --midi assets/music/midi
    python3 tools/music/boss_l1_score.py --render assets/music/boss_neon_synthwave.ogg
    python3 tools/music/boss_l1_score.py --midi assets/music/midi \
        --render assets/music/boss_neon_synthwave.ogg

Needs Python 3 with numpy and scipy (the same requirement as the SFX renderer)
and ffmpeg built with libvorbis. Renders are deterministic: every voice seeds
its own noise generator from a fixed constant.
"""
import argparse
import math
import os
import subprocess
import sys
import tempfile

import numpy as np
from scipy.io import wavfile

HERE = os.path.dirname(os.path.abspath(__file__))
TOOLS = os.path.dirname(HERE)
ROOT = os.path.dirname(TOOLS)

sys.path.insert(0, HERE)
sys.path.insert(0, os.path.join(TOOLS, 'sfx'))

from capsule_score import (  # noqa: E402
    Score, mel, arp, bassline, drums, pad, harmonize, swing, fill, write_midi,
)
import dsp  # noqa: E402

# ---------------------------------------------------------------- cue constants
CUE_ID = 'boss_neon_synthwave'
TITLE = 'Reef Warden'
BPM = 156
BARS = 40
BEATS_PER_BAR = 4
KEY = 'C#'
SCALE = 'minor'
ART_STYLE = 'neon_synthwave'
EVENT = 'boss'

# Rendering constants.
SR = dsp.SR
SEAM_SECONDS = 0.02          # loop seam fold
TAIL_SECONDS = 2.0           # ring-out room after the last bar
TARGET_RMS_DB = -15.0        # RMS approximation of the LUFS target
PEAK_CEILING_DB = -2.5       # leaves Vorbis encode headroom under -1 dBFS
VORBIS_QUALITY = '5'
FFMPEG = os.environ.get('FFMPEG', 'ffmpeg')

# Voice settings (all at the top so the character of each part is data-driven).
LEAD_PW = 0.32
LEAD_LP = 7200.0
LEAD_DETUNE = 6.0
HARM_PW = 0.5
HARM_LP = 5200.0
ARP_PW = 0.24
ARP_LP = 6400.0
BASS_DETUNE = 9.0
BASS_LP = 1900.0
SUB_LP = 900.0
PAD_LP = 2800.0
PAD_GATE_DECAY = 0.038
PAD_GATE_FLOOR = 0.42
SNARE_REVERB_DECAY = 0.9
SNARE_REVERB_MIX = 0.26


def boss_l1() -> Score:
    """Original 40-bar neon-synthwave boss loop in C# minor at 156 BPM."""
    S = Score(CUE_ID, TITLE, BPM, BARS, key=KEY, scale=SCALE, style=ART_STYLE, event=EVENT)

    lead = S.part('Lead', 'sid_pwm_lead', 0.0)
    harm = S.part('Harmony', 'pulse_harm', -0.3, -5)
    echo = S.part('Echo', 'pulse_pluck12', 0.35, -2)
    ar = S.part('Arp', 'sid_arp', 0.25, -6.5)
    ar2 = S.part('Arp2', 'pulse_pluck12', -0.25, -6)
    bass = S.part('Bass', 'sid_saw_bass', 0.0, 4.5)
    sub = S.part('Sub', 'tri_bass', 0.0, -9.5)
    padp = S.part('Pad', 'wav_pad', 0.0, -3)

    k = S.part('Kick', 'kick', 0.0, 4)
    sn = S.part('Snare', 'snare', 0.0, 7)
    hh = S.part('Hat', 'hat', 0.18, 3)
    oh = S.part('OpenHat', 'ohat', -0.12, 0)
    cr = S.part('Crash', 'crash', -0.2, 3)
    tm = S.part('Tom', 'tom', -0.15, 2)

    intro = ['C#m', 'C#m', 'A', 'B']
    a_sec = ['C#m', 'A', 'E', 'B'] * 4
    b_sec = ['F#m', 'A', 'C#m', 'B', 'E', 'B', 'C#m', 'C#m', 'F#m', 'G#m', 'A', 'B']
    brk = ['A', 'B', 'C#m', 'C#m']
    a2 = ['C#m', 'A', 'E', 'B']
    plan = intro + a_sec + b_sec + brk + a2
    assert len(plan) == BARS

    # ----- bass: supersaw 16ths, sparse in the intro, half-time in the break.
    bassline(bass, 0, intro, 'R-------R-------', octave=2, gate=0.9)
    bassline(bass, 16, a_sec, 'R.ROR.ROR.ROR.RO', octave=2, gate=0.72)
    bassline(bass, 80, b_sec, 'R.ROR.ROR.ROR.RO', octave=2, gate=0.72)
    bassline(bass, 128, brk, 'R---------------', octave=2, gate=0.96)
    bassline(bass, 144, a2, 'RRRRRRRRRRRRRRRR', octave=2, gate=0.68)
    bassline(sub, 0, plan, 'R---------------', octave=1, vel=92, gate=0.99)

    # ----- gated pads (the renderer applies a 16th-note amplitude gate).
    pad(padp, 0, intro, octave=4, vel=56)
    pad(padp, 16, a_sec, octave=4, vel=58)
    pad(padp, 80, b_sec, octave=4, vel=54)
    pad(padp, 128, brk, octave=4, vel=64)
    pad(padp, 144, a2, octave=4, vel=60)

    # ----- arpeggios.
    pat = [0, 2, 1, 4, 2, 1, 3, 4, 0, 2, 1, 4, 5, 4, 2, 1]
    arp(ar, 0, intro, pat, step=0.25, octave=4, vel=64, accent=4)
    arp(ar, 16, a_sec, pat, step=0.25, octave=4, vel=82, accent=4)
    arp(ar, 80, b_sec, pat, step=0.25, octave=4, vel=80, accent=4)
    arp(ar, 128, brk, pat, step=0.25, octave=4, vel=58)
    arp(ar, 144, a2, pat, step=0.25, octave=4, vel=86, accent=4)
    arp(ar2, 80, b_sec[4:], [0, None, 2, None, 1, None, 3, None],
        step=0.5, octave=5, vel=66)

    # ----- drums.
    drums(hh, 0, 4, '..x...x...x...x.', vel=58)
    drums(k, 0, 2, 'x.......x.......', vel=84)
    drums(k, 2, 2, 'x...x...x...x...', vel=92)
    drums(oh, 0, 4, '....x.......x...', vel=60)

    for start, bars in ((16, 16), (144, 4)):
        drums(k, start, bars, 'x...x...x...x...')
        drums(sn, start, bars, '....X.......X...')
        drums(hh, start, bars, 'xgx.xgx.xgx.xgxg')
        drums(oh, start, bars, '..x...x...x...x.', dur=0.45)

    drums(k, 80, 12, 'x...x...x..x....')
    drums(sn, 80, 12, '....X..g....X.g.')
    drums(hh, 80, 12, 'xgx.xgx.xgx.xgxg')
    drums(oh, 80, 12, '..x...x...x...x.', dur=0.45)

    drums(k, 128, 4, 'x.........x.....', vel=86)
    drums(hh, 128, 4, 'x.x.x.x.x.x.x.x.', vel=56)
    drums(oh, 128, 4, '....x.......x...', vel=58)

    for b in (0, 16, 80, 144):
        cr.n(b, 64, 110, 3)
    for b in (15, 79, 127, 143, 159):
        fill(tm, b, 1, 52, 94)

    # ----- A section melody (16 bars).
    ta = (
        "C#5:.5 E5:.5 G#5:.5 C#6:1.5 B5:.5 G#5:.5 |"
        " A5:.5 G#5:.5 E5:.5 C#5:1 D#5:1.5 |"
        " E5:.5 G#5:.5 B5:.5 E6:1.5 D#6:.5 B5:.5 |"
        " B5:1 G#5:1 D#5:2 |"
        " F#5:.5 A5:.5 C#6:.5 F#6:1.5 E6:.5 C#6:.5 |"
        " B5:.5 A5:.5 G#5:.5 E5:1 F#5:1.5 |"
        " G#5:.5 B5:.5 D#6:.5 G#6:1.5 F#6:.5 D#6:.5 |"
        " C#6:1.5 B5:.5 G#5:2 |"
        " C#6:1 E6:.5 D#6:.5 C#6:1 G#5:1 |"
        " A5:1 C#6:.5 B5:.5 A5:1 E5:1 |"
        " F#5:.5 A5:.5 C#6:.5 F#6:1 E6:.5 C#6:.5 |"
        " D#6:1.5 C#6:.5 B5:2 |"
        " E6:1.5 D#6:.5 C#6:1 B5:1 |"
        " A5:.5 B5:.5 C#6:1 E6:1 F#6:1 |"
        " G#6:1.5 F#6:.5 E6:1 D#6:1 |"
        " C#6:3 r:1"
    )
    mel(lead, 16, ta, 104)
    harmonize(lead, harm, S, -2, 0.78, start=48, end=80)

    # ----- B section melody (12 bars).
    tb = (
        "F#5:.5 G#5:.5 A5:.5 C#6:1.5 B5:.5 A5:.5 |"
        " G#5:1 E5:1 B4:2 |"
        " C#5:.5 E5:.5 G#5:.5 C#6:1.5 B5:.5 G#5:.5 |"
        " A5:2 F#5:2 |"
        " D#6:1.5 C#6:.5 B5:1 G#5:1 |"
        " E6:1.5 D#6:.5 C#6:1 B5:1 |"
        " A5:.5 B5:.5 C#6:.5 E6:1.5 D#6:.5 C#6:.5 |"
        " B5:2 G#5:1 D#5:1 |"
        " E5:.5 G#5:.5 B5:.5 E6:1 F#6:1.5 |"
        " G#6:1.5 F#6:.5 E6:1 B5:1 |"
        " C#6:.5 B5:.5 A5:.5 G#5:.5 F#5:1 E5:1 |"
        " C#5:3 r:1"
    )
    mel(lead, 80, tb, 102)
    harmonize(lead, harm, S, -2, 0.7, start=112, end=128)

    # ----- break: echoing lead over the pulled-back groove.
    tbrk = "A5:3 B5:1 | C#6:3 B5:1 | G#5:2 E5:2 | C#5:4"
    mel(lead, 128, tbrk, 92, gate=0.98)
    mel(echo, 128, tbrk, 66, gate=0.9)

    # ----- final A phrase.
    ta2 = (
        "C#5:.5 E5:.5 G#5:.5 C#6:1.5 B5:.5 G#5:.5 |"
        " A5:.5 G#5:.5 E5:.5 C#5:1 D#5:1.5 |"
        " E5:.5 G#5:.5 B5:.5 E6:1.5 D#6:.5 B5:.5 |"
        " B5:1 G#5:1 D#5:2"
    )
    mel(lead, 144, ta2, 110)
    harmonize(lead, harm, S, -2, 0.8, start=144, end=160)
    for (b, p, v, d) in [x for x in lead.notes if x[0] >= 144]:
        echo.n(b + 0.75, p, v * 0.5, d)

    return S


# ---------------------------------------------------------------- synthesis
def _freq(note: int) -> float:
    return 440.0 * 2.0 ** ((note - 69) / 12.0)


def _gated(dur: float, bpm: float) -> np.ndarray:
    """Pumping 16th-note gate for pads."""
    n = dsp.n_samples(dur)
    t = np.arange(n) / SR
    step = 60.0 / bpm / 4.0
    phase = np.mod(t, step)
    return PAD_GATE_FLOOR + (1.0 - PAD_GATE_FLOOR) * np.exp(-phase / PAD_GATE_DECAY)


def _voice_lead(freq: float, dur: float, vel: float, rng) -> np.ndarray:
    n = dsp.n_samples(dur + 0.07)
    f = dsp.const(freq, dur + 0.07)
    t = np.arange(n) / SR
    vib = 1.0 + 0.006 * np.sin(2 * np.pi * 5.5 * t + 0.4) * np.minimum(1.0, t / 0.12)
    x = dsp.osc(f * vib, 'pulse', pw=LEAD_PW) * 0.7
    x += dsp.osc(f * 2.0 ** (LEAD_DETUNE / 1200.0) * vib, 'pulse', pw=0.5) * 0.3
    env = dsp.adsr(dur + 0.07, 0.008, 0.11, 0.66, 0.06)
    return dsp.lowpass(x * env, LEAD_LP) * vel


def _voice_harm(freq: float, dur: float, vel: float, rng) -> np.ndarray:
    n = dsp.n_samples(dur + 0.05)
    f = dsp.const(freq, dur + 0.05)
    x = dsp.osc(f, 'pulse', pw=HARM_PW)
    env = dsp.adsr(dur + 0.05, 0.012, 0.09, 0.7, 0.05)
    return dsp.lowpass(x * env, HARM_LP) * vel


def _voice_arp(freq: float, dur: float, vel: float, rng) -> np.ndarray:
    n = dsp.n_samples(dur + 0.03)
    f = dsp.const(freq, dur + 0.03)
    x = dsp.osc(f, 'pulse', pw=ARP_PW)
    env = dsp.adsr(dur + 0.03, 0.004, 0.07, 0.28, 0.03)
    return dsp.lowpass(x * env, ARP_LP) * vel


def _voice_pluck(freq: float, dur: float, vel: float, rng) -> np.ndarray:
    n = dsp.n_samples(dur + 0.04)
    f = dsp.const(freq, dur + 0.04)
    x = dsp.osc(f, 'pulse', pw=0.14) * 0.7 + dsp.osc(f, 'sine') * 0.3
    env = dsp.adsr(dur + 0.04, 0.003, 0.09, 0.0, 0.04)
    return dsp.lowpass(x * env, 5600.0) * vel


def _voice_bass(freq: float, dur: float, vel: float, rng) -> np.ndarray:
    n = dsp.n_samples(dur + 0.06)
    f = dsp.const(freq, dur + 0.06)
    x = dsp.supersaw(f, voices=3, detune_cents=BASS_DETUNE)
    env = dsp.adsr(dur + 0.06, 0.004, 0.06, 0.8, 0.05)
    return dsp.lowpass(x * env, BASS_LP) * vel


def _voice_sub(freq: float, dur: float, vel: float, rng) -> np.ndarray:
    n = dsp.n_samples(dur + 0.05)
    f = dsp.const(freq, dur + 0.05)
    x = dsp.osc(f, 'tri')
    env = dsp.adsr(dur + 0.05, 0.01, 0.05, 0.9, 0.05)
    return dsp.lowpass(x * env, SUB_LP) * vel


def _voice_pad(freq: float, dur: float, vel: float, rng) -> np.ndarray:
    n = dsp.n_samples(dur + 0.1)
    f = dsp.const(freq, dur + 0.1)
    x = dsp.osc(f, 'saw') * 0.45 + dsp.osc(f * 1.003, 'saw') * 0.35
    x += dsp.osc(f * 0.5, 'tri') * 0.2
    env = dsp.adsr(dur + 0.1, 0.06, 0.15, 0.85, 0.1)
    gate = _gated(dur + 0.1, BPM)
    return dsp.lowpass(x * env * gate, PAD_LP) * vel


def _voice_kick(dur: float, vel: float, rng, note: int = 60) -> np.ndarray:
    n = dsp.n_samples(0.3)
    sweep = dsp.exp_sweep(128.0, 44.0, 0.3, curve=1.6)
    body = dsp.osc(sweep, 'sine') * dsp.env_exp(0.3, 0.16, 0.001)
    click = dsp.noise(0.3, rng) * dsp.env_exp(0.3, 0.012, 0.0)
    return (body + click * 0.18) * vel


def _voice_snare(dur: float, vel: float, rng, note: int = 60) -> np.ndarray:
    n = dsp.n_samples(0.34)
    noise = dsp.noise(0.34, rng)
    noise = dsp.bandpass(noise, 900.0, 7200.0) * dsp.env_exp(0.34, 0.17, 0.001)
    tone = dsp.osc(dsp.const(182.0, 0.34), 'sine') * dsp.env_exp(0.34, 0.1, 0.001)
    dry = (noise * 0.85 + tone * 0.5) * vel
    wet = dsp.reverb(dry, size=1.15, decay=SNARE_REVERB_DECAY, mix=SNARE_REVERB_MIX, damp=6500.0)
    return wet * 2.0


def _voice_hat(dur: float, vel: float, rng, note: int = 60) -> np.ndarray:
    x = dsp.noise(0.07, rng)
    return dsp.highpass(x, 8200.0) * dsp.env_exp(0.07, 0.028, 0.0) * vel


def _voice_ohat(dur: float, vel: float, rng, note: int = 60) -> np.ndarray:
    x = dsp.noise(0.24, rng)
    return dsp.highpass(x, 6200.0) * dsp.env_exp(0.24, 0.17, 0.0) * vel


def _voice_crash(dur: float, vel: float, rng, note: int = 60) -> np.ndarray:
    x = dsp.noise(1.5, rng)
    x = dsp.highpass(x, 3600.0) * dsp.env_exp(1.5, 1.1, 0.0)
    x += dsp.osc(dsp.const(3200.0, 1.5), 'sine') * dsp.env_exp(1.5, 0.5, 0.0) * 0.08
    return x * vel


def _voice_tom(dur: float, vel: float, rng, note: int = 60) -> np.ndarray:
    f0 = _freq(note)
    sweep = dsp.exp_sweep(f0, f0 * 0.58, 0.28, curve=1.2)
    return dsp.osc(sweep, 'sine') * dsp.env_exp(0.28, 0.2, 0.001) * vel


MELODIC = {
    'sid_pwm_lead': _voice_lead,
    'pulse_harm': _voice_harm,
    'sid_arp': _voice_arp,
    'pulse_pluck12': _voice_pluck,
    'sid_saw_bass': _voice_bass,
    'tri_bass': _voice_sub,
    'wav_pad': _voice_pad,
}
DRUMS = {
    'kick': _voice_kick,
    'snare': _voice_snare,
    'hat': _voice_hat,
    'ohat': _voice_ohat,
    'crash': _voice_crash,
    'tom': _voice_tom,
}
# Fixed per-voice seeds keep the render deterministic.
SEEDS = {name: 0x5EED0000 + i for i, name in enumerate(sorted(list(MELODIC) + list(DRUMS)))}


def _add(buffer: np.ndarray, x: np.ndarray, start: int) -> None:
    if start >= len(buffer) or len(x) == 0:
        return
    end = min(len(buffer), start + len(x))
    buffer[start:end] += x[:end - start]


def _render_pass(score: Score) -> tuple[np.ndarray, np.ndarray]:
    """One performance of the score as stereo float64 (left, right)."""
    loop_seconds = score.beats * 60.0 / score.bpm
    n = dsp.n_samples(loop_seconds + TAIL_SECONDS)
    left = np.zeros(n)
    right = np.zeros(n)
    beat_s = 60.0 / score.bpm
    for part in score.parts:
        rng = np.random.default_rng(SEEDS[part.voice])
        pan = max(-1.0, min(1.0, part.pan))
        theta = (pan + 1.0) * math.pi / 4.0
        gl, gr = math.cos(theta), math.sin(theta)
        gain = 10.0 ** (part.gain_db / 20.0)
        bus = np.zeros(n)
        if part.voice in DRUMS:
            fn = DRUMS[part.voice]
            cache: dict[int, np.ndarray] = {}
            for (b, p, v, d) in part.notes:
                key = p if part.voice == 'tom' else 0
                if key not in cache:
                    cache[key] = fn(0.0, 1.0, rng, p)
                _add(bus, cache[key] * (v / 127.0), int(round(b * beat_s * SR)))
        else:
            fn = MELODIC[part.voice]
            for (b, p, v, d) in part.notes:
                dur = max(0.02, d * beat_s)
                x = fn(_freq(p), dur, v / 127.0, rng)
                _add(bus, x, int(round(b * beat_s * SR)))
        left += bus * (gl * gain)
        right += bus * (gr * gain)
    return left, right


def _loop_seam(left: np.ndarray, right: np.ndarray, loop_samples: int) -> tuple[np.ndarray, np.ndarray]:
    """Two identical passes, then cut the second and fold the 20 ms seam."""
    n = len(left)
    total = n + loop_samples
    tl = np.zeros(total)
    tr = np.zeros(total)
    tl[:n] += left
    tr[:n] += right
    tl[loop_samples:loop_samples + n] += left
    tr[loop_samples:loop_samples + n] += right

    x = dsp.n_samples(SEAM_SECONDS)
    out_l = tl[loop_samples:loop_samples + loop_samples].copy()
    out_r = tr[loop_samples:loop_samples + loop_samples].copy()
    w = np.linspace(0.0, 1.0, x)
    cont_l = tl[2 * loop_samples:2 * loop_samples + x]
    cont_r = tr[2 * loop_samples:2 * loop_samples + x]
    out_l[:x] = out_l[:x] * w + cont_l * (1.0 - w)
    out_r[:x] = out_r[:x] * w + cont_r * (1.0 - w)
    return out_l, out_r


def _master(left: np.ndarray, right: np.ndarray) -> tuple[np.ndarray, np.ndarray]:
    """Loudness-match to about -15 LUFS-ish RMS, keep the peak under -1 dBFS."""
    rms = math.sqrt(float(np.mean((left * left + right * right) * 0.5)))
    left = left * (10.0 ** ((TARGET_RMS_DB - 20.0 * math.log10(rms + 1e-12)) / 20.0))
    right = right * (10.0 ** ((TARGET_RMS_DB - 20.0 * math.log10(rms + 1e-12)) / 20.0))
    ceiling = 10.0 ** (PEAK_CEILING_DB / 20.0)
    peak = max(float(np.max(np.abs(left))), float(np.max(np.abs(right))))
    if peak > ceiling:
        left = dsp.soft_limit(left, ceiling=ceiling)
        right = dsp.soft_limit(right, ceiling=ceiling)
    return left, right


def encode(left: np.ndarray, right: np.ndarray, path: str) -> None:
    """44.1 kHz stereo Vorbis q5, bitexact, no tags."""
    stereo = np.stack([left, right], axis=1)
    pcm = (np.clip(stereo, -1.0, 1.0) * 32767.0).astype(np.int16)
    os.makedirs(os.path.dirname(os.path.abspath(path)), exist_ok=True)
    with tempfile.TemporaryDirectory() as tmp:
        wav = os.path.join(tmp, 'in.wav')
        wavfile.write(wav, SR, pcm)
        subprocess.run([
            FFMPEG, '-y', '-loglevel', 'error', '-i', wav,
            '-ar', str(SR), '-ac', '2', '-c:a', 'libvorbis', '-q:a', VORBIS_QUALITY,
            '-fflags', '+bitexact', '-flags:a', '+bitexact',
            '-map_metadata', '-1', path,
        ], check=True)


def render(score: Score, path: str) -> tuple[float, float, float]:
    """Render the score to `path`; returns (seconds, RMS dB, peak dB)."""
    left, right = _render_pass(score)
    loop_samples = dsp.n_samples(score.beats * 60.0 / score.bpm)
    left, right = _loop_seam(left, right, loop_samples)
    left, right = _master(left, right)
    encode(left, right, path)
    rms_db = 20.0 * math.log10(math.sqrt(float(np.mean((left * left + right * right) * 0.5))) + 1e-12)
    peak = max(float(np.max(np.abs(left))), float(np.max(np.abs(right))))
    return len(left) / SR, rms_db, 20.0 * math.log10(peak + 1e-12)


def main() -> None:
    ap = argparse.ArgumentParser(description=__doc__.split('\n')[0])
    ap.add_argument('--midi', help='folder to write boss_neon_synthwave.mid into')
    ap.add_argument('--render', help='write the stereo Vorbis OGG to this path')
    args = ap.parse_args()

    score = boss_l1()
    print('%-24s %3d bpm %3d bars %6.2f s  %s' % (score.id, score.bpm, score.bars, score.seconds(), score.kind))
    if args.midi:
        os.makedirs(args.midi, exist_ok=True)
        out = os.path.join(args.midi, score.id + '.mid')
        write_midi(score, out)
        print('midi -> %s' % out)
    if args.render:
        seconds, rms_db, peak_db = render(score, args.render)
        print('ogg  -> %s  %.2f s  rms %5.1f dB  peak %5.1f dB  %.1f KB'
              % (args.render, seconds, rms_db, peak_db, os.path.getsize(args.render) / 1024.0))


if __name__ == '__main__':
    main()
