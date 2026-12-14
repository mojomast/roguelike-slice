#!/usr/bin/env python3
"""Boss loop for level 2, "Iron Lattice" (hard-surface pixel): "Lattice Siege".

An original NES-march boss cue: two pulse channels in duet, triangle bass and
noise-channel drums. It shares no material with the shared boss loop ("Core
Warden") or with the level's stage loop ("Iron Lattice March"); see
docs/progress/MUS-BOSS-L2.md for the structure.

    python3 tools/music/boss_l2_score.py --midi assets/music/midi
    python3 tools/music/boss_l2_score.py --render assets/music/boss_hardsurface_pixel.ogg

The MIDI is written through capsule_score.write_midi (same format as the rest of
the soundtrack). The OGG is synthesised here with the repository's SFX toolkit
(tools/sfx/dsp.py, numpy + scipy) instead of the external chip renderer: chip voices, a two-pass
render cut to whole bars so tails ring into the loop, a 20 ms seam crossfade,
and a -15 dBFS RMS / peak-under--1-dBFS master into 44.1 kHz stereo Vorbis q5.
Renders are deterministic (fixed per-voice seeds, no network, no samples).
"""
import argparse
import os
import subprocess
import sys
import tempfile
import wave
import zlib

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
sys.path.insert(0, HERE)
sys.path.insert(0, os.path.join(ROOT, 'tools', 'sfx'))

from capsule_score import (Score, arp, bassline, drums, fill, harmonize, mel,  # noqa: E402
                           pad, swing, write_midi)
import dsp  # noqa: E402

# --- musical constants -----------------------------------------------------------
BPM = 164
BARS = 40
KEY = 'B'
SCALE = 'minor'
CUE_ID = 'boss_hardsurface_pixel'
MIDI_NAME = CUE_ID + '.mid'

# --- render/master constants -----------------------------------------------------
SR = dsp.SR
TAIL_SECONDS = 4.0        # audio rendered past the loop point (two-pass render)
SEAM_SECONDS = 0.020      # loop seam crossfade
TARGET_RMS_DB = -15.0     # loudness approximation
PEAK_CEILING = 0.78       # encode headroom: Vorbis can overshoot ~0.6 dB
LIMIT_KNEE = 0.90

# Base mix gain per voice; the score's part gains/velocities scale on top.
VOICE_MIX = {
    'pulse_lead25': 0.24, 'pulse_harm': 0.16, 'tri_bass': 0.34,
    'kick': 0.52, 'snare': 0.30, 'hat': 0.10, 'crash': 0.16, 'tom': 0.22,
}
VOICE_PAN = {
    'pulse_lead25': -0.10, 'pulse_harm': 0.16, 'tri_bass': 0.0,
    'kick': 0.0, 'snare': -0.08, 'hat': 0.24, 'crash': -0.20, 'tom': 0.16,
}


# --- the cue ---------------------------------------------------------------------
def boss_l2():
    S = Score(CUE_ID, 'Lattice Siege', BPM, BARS, key=KEY, scale=SCALE,
              style='hardsurface_pixel', event='boss')
    lead = S.part('Lead', 'pulse_lead25', -0.10)
    harm = S.part('Harmony', 'pulse_harm', 0.16, -2)
    bass = S.part('Bass', 'tri_bass')
    k = S.part('Kick', 'kick'); sn = S.part('Snare', 'snare'); hh = S.part('Hat', 'hat', 0.24)
    cr = S.part('Crash', 'crash', -0.2); tm = S.part('Tom', 'tom', 0.16)

    intro = ['Bm', 'Bm', 'G', 'F#']
    A = ['Bm', 'G', 'A', 'F#', 'Bm', 'G', 'A', 'F#']
    Bc = ['G', 'A', 'F#', 'Bm', 'Em', 'F#', 'Bm', 'F#']
    brk = ['Bm', 'G', 'A', 'F#']
    A3 = ['Bm', 'G', 'A', 'F#']
    end = ['Bm', 'G', 'F#', 'Bm']
    plan = intro + A + A + Bc + brk + A3 + end
    assert len(plan) == BARS

    bassline(bass, 0, plan, 'R.R.R.O.R.R.5.R.', vel=112, gate=0.7)

    # March kit: driving kick, snare backbeat with ghosts, tight noise hats.
    drums(k, 0, BARS, 'x..x..x...x..x..', vel=104)
    drums(hh, 0, 4, 'x.x.x.x.x.x.x.x.', vel=72)
    drums(hh, 4, 36, 'x.x.x.x.x.x.x.x.', vel=82)
    drums(sn, 0, 4, 'x.x.x.x.x.x.x.x.', vel=64)
    drums(sn, 4, 36, '....x..g....x..g', vel=98)
    drums(sn, 80, 8, '....x..g..g.x..g', vel=100)
    for beat in (0, 16, 48, 80, 112, 128):
        cr.n(beat, 64, 112, 3)
    for beat in (15, 47, 79, 111, 127, 143):
        fill(tm, beat, 1.0, 52, 92)
    for beat in (14, 78, 126):
        fill(sn, beat, 1.0, 50, 84)

    TA = ("B4:.5 D5:.5 F#5:.5 B5:1.5 A5:.5 F#5:.5 | G5:1.5 F#5:.5 E5:1 D5:1 |"
          "E5:.5 A5:.5 C#6:1 B5:.5 A5:.5 E5:1 | F#5:1.5 E5:.5 C#5:1 B4:1 |"
          "B4:.5 D5:.5 F#5:.5 B5:1.5 D6:.5 B5:.5 | A5:1.5 G5:.5 E5:1 D5:1 |"
          "E5:.5 F#5:.5 G5:.5 A5:.5 B5:1.5 D6:.5 | C#6:2 B5:1.5 F#5:.5")
    TB = ("F#5:1 A5:1 C#6:1.5 B5:.5 | A5:1 E5:1 C#5:1.5 B4:.5 |"
          "D5:.5 E5:.5 F#5:.5 A5:.5 B5:1 D6:1 | C#6:1.5 B5:.5 A#5:1 F#5:1 |"
          "G5:1 B5:1 D6:1.5 C#6:.5 | C#6:1 A#5:1 F#5:1.5 E5:.5 |"
          "B5:.5 C#6:.5 D6:.5 E6:.5 F#6:1.5 D6:.5 | C#6:2 A#5:1.5 F#5:.5")
    TEND = "B5:1 D6:1 F#6:2 | E6:1.5 D6:.5 B5:2 | C#6:1 A#5:1 F#5:1 B5:1 | B5:2.5 r:1.5"

    mel(lead, 0, "r:12 B4:1 D5:1 F#5:1 A5:1", 96)
    mel(lead, 16, TA, 106)
    mel(lead, 48, TA, 108)
    harmonize(lead, harm, S, -2, 0.82, start=48, end=80)
    mel(lead, 80, TB, 108)
    harmonize(lead, harm, S, -2, 0.82, start=80, end=112)
    mel(lead, 112, "F#5:4 | D5:4 | B4:2 C#5:2 | F#5:2 A#5:2", 94, gate=0.98)
    mel(lead, 128, "B4:.5 D5:.5 F#5:.5 B5:1.5 A5:.5 F#5:.5 | G5:1.5 F#5:.5 E5:1 D5:1 |"
                   "E5:.5 A5:.5 C#6:1 B5:.5 A5:.5 E5:1 | F#5:1.5 E5:.5 C#5:1 B4:1", 110)
    mel(lead, 144, TEND, 112)
    harmonize(lead, harm, S, 2, 0.8, start=128, end=160)
    return S


# --- chip voices -----------------------------------------------------------------
def _hz(midi):
    return 440.0 * 2.0 ** ((midi - 69) / 12.0)


def _pad_to(x, n):
    if len(x) >= n:
        return x[:n]
    return np.concatenate([x, np.zeros(n - len(x))])


def _pulse_note(freq, dur, tail, pw):
    total = dur + tail
    f = dsp.const(freq, total)
    x = dsp.osc(f, 'pulse', pw=pw)
    return x * dsp.adsr(total, 0.004, 0.07, 0.70, tail)


def _tri_note(freq, dur, tail):
    total = dur + tail
    x = dsp.osc(dsp.const(freq, total), 'tri')
    return x * dsp.adsr(total, 0.003, 0.03, 0.88, tail)


def _kick(rng):
    dur = 0.16
    body = dsp.osc(dsp.exp_sweep(150.0, 44.0, dur, 2.2), 'sine') * dsp.env_exp(dur, 0.11, 0.001)
    click = _pad_to(dsp.noise(0.01, rng), dsp.n_samples(dur)) * dsp.env_exp(dur, 0.006, 0.0)
    return body + 0.35 * click


def _snare(rng):
    dur = 0.20
    body = dsp.osc(dsp.const(184.0, dur), 'tri') * dsp.env_exp(dur, 0.05, 0.001)
    rattle = dsp.noise(dur, rng) * dsp.env_exp(dur, 0.10, 0.001)
    return dsp.highpass(0.45 * body + 0.95 * rattle, 380.0)


def _hat(rng):
    dur = 0.06
    return dsp.highpass(dsp.noise(dur, rng) * dsp.env_exp(dur, 0.017, 0.0), 6500.0)


def _crash(rng):
    dur = 1.7
    x = dsp.noise(dur, rng) * dsp.env_exp(dur, 0.95, 0.001)
    return dsp.highpass(x, 3200.0) + 0.12 * dsp.osc(dsp.const(520.0, dur), 'tri') * dsp.env_exp(dur, 0.4, 0.001)


def _tom(rng):
    dur = 0.26
    body = dsp.osc(dsp.exp_sweep(190.0, 96.0, dur, 1.8), 'sine') * dsp.env_exp(dur, 0.18, 0.001)
    return body + 0.08 * _pad_to(dsp.noise(0.02, rng), dsp.n_samples(dur)) * dsp.env_exp(dur, 0.02, 0.0)


DRUMS = {'kick': _kick, 'snare': _snare, 'hat': _hat, 'crash': _crash, 'tom': _tom}


def _drum_sample(voice):
    rng = np.random.default_rng(zlib.crc32(voice.encode('utf-8')))
    return DRUMS[voice](rng)


# --- rendering -------------------------------------------------------------------
def render(S):
    """Two-pass stereo render: the loop is cut from the start of the second pass
    so tails ring into the loop head; the seam is then crossfaded."""
    loop_n = dsp.n_samples(S.seconds())
    pass_n = loop_n + dsp.n_samples(TAIL_SECONDS)
    left = np.zeros(pass_n * 2)
    right = np.zeros(pass_n * 2)
    spb = 60.0 / S.bpm
    drum_cache = {v: _drum_sample(v) for v in DRUMS}

    for part in S.parts:
        base = VOICE_MIX.get(part.voice, 0.2) * 10.0 ** (part.gain_db / 20.0)
        pan = VOICE_PAN.get(part.voice, part.pan)
        angle = (pan + 1.0) * np.pi / 4.0
        gl, gr = np.cos(angle), np.sin(angle)
        for i, (beat, pitch, vel, dur_beats) in enumerate(part.notes):
            if part.voice in DRUMS:
                sig = drum_cache[part.voice]
                tail = 0.0
            elif part.voice == 'tri_bass':
                tail = 0.10
                sig = _tri_note(_hz(pitch), dur_beats * spb, tail)
            else:
                tail = 0.09
                pw = 0.25 if part.voice == 'pulse_lead25' else 0.5
                sig = _pulse_note(_hz(pitch), dur_beats * spb, tail, pw)
            gain = base * (vel / 100.0) ** 1.2
            start = dsp.n_samples(beat * spb)
            for offset in (0, loop_n):
                at = start + offset
                end = min(len(left), at + len(sig))
                if end <= at:
                    continue
                seg = sig[:end - at]
                left[at:end] += seg * gain * gl
                right[at:end] += seg * gain * gr

    loop_l = left[loop_n:2 * loop_n].copy()
    loop_r = right[loop_n:2 * loop_n].copy()

    # Blend the seam with the audio that really precedes the loop point.
    n = dsp.n_samples(SEAM_SECONDS)
    ramp = np.linspace(0.0, 1.0, n)
    loop_l[:n] = loop_l[:n] * ramp + left[loop_n - n:loop_n] * (1.0 - ramp)
    loop_r[:n] = loop_r[:n] * ramp + right[loop_n - n:loop_n] * (1.0 - ramp)
    return loop_l, loop_r


def master(left, right):
    left = dsp.highpass(left, 28.0)
    right = dsp.highpass(right, 28.0)
    rms = float(np.sqrt(np.mean(np.concatenate([left, right]) ** 2)))
    gain = 10.0 ** ((TARGET_RMS_DB - 20.0 * np.log10(rms + 1e-12)) / 20.0)
    left *= gain
    right *= gain
    left = dsp.soft_limit(left, ceiling=PEAK_CEILING, knee=LIMIT_KNEE)
    right = dsp.soft_limit(right, ceiling=PEAK_CEILING, knee=LIMIT_KNEE)
    peak = float(max(np.abs(left).max(), np.abs(right).max()))
    if peak > PEAK_CEILING:
        left *= PEAK_CEILING / peak
        right *= PEAK_CEILING / peak
    return left, right


def _write_wav(path, left, right):
    pcm = np.empty(len(left) * 2, dtype=np.int16)
    pcm[0::2] = (np.clip(left, -1.0, 1.0) * 32767.0).astype(np.int16)
    pcm[1::2] = (np.clip(right, -1.0, 1.0) * 32767.0).astype(np.int16)
    with wave.open(path, 'wb') as f:
        f.setnchannels(2)
        f.setsampwidth(2)
        f.setframerate(SR)
        f.writeframes(pcm.tobytes())


def render_ogg(S, path):
    left, right = master(*render(S))
    ffmpeg = os.environ.get('FFMPEG', 'ffmpeg')
    os.makedirs(os.path.dirname(os.path.abspath(path)), exist_ok=True)
    with tempfile.TemporaryDirectory() as tmp:
        wav = os.path.join(tmp, 'boss_l2.wav')
        _write_wav(wav, left, right)
        subprocess.run([ffmpeg, '-y', '-loglevel', 'error', '-i', wav, '-ar', str(SR), '-ac', '2',
                        '-c:a', 'libvorbis', '-q:a', '5', '-fflags', '+bitexact', '-flags:a', '+bitexact',
                        '-map_metadata', '-1', path], check=True)
    peak = float(max(np.abs(left).max(), np.abs(right).max()))
    rms = float(np.sqrt(np.mean(np.concatenate([left, right]) ** 2)))
    print('%-24s %3d bpm %2d bars %6.2f s  rms %5.1f dB  peak %5.1f dB  %6.1f KB  -> %s'
          % (S.id, S.bpm, S.bars, S.seconds(), 20.0 * np.log10(rms + 1e-12),
             20.0 * np.log10(peak + 1e-12), os.path.getsize(path) / 1024.0, path))


def main():
    ap = argparse.ArgumentParser(description=__doc__.split('\n')[0])
    ap.add_argument('--midi', help='folder to write %s into' % MIDI_NAME)
    ap.add_argument('--render', help='write the loop OGG to this path')
    ap.add_argument('--list', action='store_true', help='print the cue summary')
    args = ap.parse_args()
    S = boss_l2()
    if args.list or (not args.midi and not args.render):
        print('%-24s %-16s %3d bpm %2d bars %6.2f s  %s'
              % (S.id, S.title, S.bpm, S.bars, S.seconds(), S.kind))
    if args.midi:
        os.makedirs(args.midi, exist_ok=True)
        write_midi(S, os.path.join(args.midi, MIDI_NAME))
        print('midi -> %s' % os.path.join(args.midi, MIDI_NAME))
    if args.render:
        render_ogg(S, args.render)


if __name__ == '__main__':
    main()
