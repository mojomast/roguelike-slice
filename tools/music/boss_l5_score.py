"""Level 5 boss loop: "Marrow Engine" (boss_biomech).

Pure Python for the score; rendering uses the repo's SFX toolkit (numpy +
scipy) and ffmpeg/libvorbis. The music is fully original: every note and
pattern below is composed for this cue, with fixed seeds for the noise drums.

    python3 tools/music/boss_l5_score.py --midi assets/music/midi
    python3 tools/music/boss_l5_score.py --render assets/music/boss_biomech.ogg
"""
import argparse
import os
import subprocess
import sys
import tempfile
import zlib

import numpy as np
from scipy.io import wavfile

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
sys.path.insert(0, HERE)
sys.path.insert(0, os.path.join(ROOT, 'tools', 'sfx'))

from capsule_score import Score, mel, arp, bassline, drums, pad, harmonize, swing, fill, write_midi  # noqa: E402
import dsp  # noqa: E402

BPM = 108.0
BARS = 40
KEY = 'C#'
SCALE = 'phrygian'
STYLE = 'biomech'
LOOP_ID = 'boss_biomech'
TARGET_RMS_DB = -15.0
PEAK_CEIL = 0.89  # about -1 dBFS
SEAM_FADE_S = 0.020
TAIL_S = 3.0
FFMPEG = os.environ.get('FFMPEG', 'ffmpeg')

# Phrygian root walk: intro, A1 (12), B (8), break (4), A2 (8), outro (4).
PLAN = (['C#m', 'C#m', 'D', 'C#m'] +
        ['C#m', 'C#m', 'D', 'C#m', 'A', 'G#m', 'C#m', 'D', 'E', 'D', 'C#m', 'G#m'] +
        ['F#m', 'F#m', 'E', 'D', 'C#m', 'Bm', 'C#m', 'D'] +
        ['C#m', 'D', 'C#m', 'G#m'] +
        ['C#m', 'C#m', 'D', 'C#m', 'A', 'G#m', 'C#m', 'D'] +
        ['C#m', 'D', 'C#m', 'C#m'])

# Syncopated 7/8-feel patterns inside a 4/4 bar: the last 16th is left open.
BUZZ_GALLOP = 'R.OR..R.R.OR..R.'
BUZZ_HEAVY = 'R.ROR.R.R.ROR.R.'
KICK_MECH = 'x..x..x...x..x..'
METAL_SYNC = '..x.....x.x...x.'
HAT_GHOST = 'xgx.xgx.xgx.xgxg'


def boss_l5() -> Score:
    S = Score(LOOP_ID, 'Marrow Engine (Boss)', BPM, BARS, key=KEY, scale=SCALE,
              style=STYLE, event='boss')
    lead = S.part('Lead', 'sid_detune', 0.12, 0)
    harm = S.part('Harmony', 'pulse_harm', -0.2, -4)
    ghost = S.part('Ghost', 'sid_detune', -0.4, -8)
    buzz = S.part('Buzz', 'psg_buzz', -0.05)
    sub = S.part('Sub', 'tri_bass', 0.0, -2)
    drone = S.part('Drone', 'pulse_pad', 0.0, -6)
    tick = S.part('Tick', 'psg_lead', 0.35, -12)
    k = S.part('Kick', 'kick', 0.0, 0)
    sn = S.part('Snare', 'snare', 0.1, -1)
    hh = S.part('Hat', 'hat', 0.25, -4)
    oh = S.part('OpenHat', 'ohat', -0.2, -6)
    mt = S.part('Metal', 'metal', 0.3, -3)
    tm = S.part('Tom', 'tom', -0.25, -3)
    cr = S.part('Crash', 'crash', -0.15, -2)

    # ---- bass and low end: buzzy PSG 16ths under a sustained triangle sub.
    bassline(buzz, 0, PLAN[0:4], 'R-------R-------', octave=2, vel=98, gate=0.95)
    bassline(buzz, 16, PLAN[4:16], BUZZ_GALLOP, octave=2, vel=104, gate=0.55)
    bassline(buzz, 64, PLAN[16:24], BUZZ_HEAVY, octave=2, vel=108, gate=0.5)
    bassline(buzz, 96, PLAN[24:28], 'R-------O-------', octave=2, vel=100, gate=0.9)
    bassline(buzz, 112, PLAN[28:36], BUZZ_GALLOP, octave=2, vel=106, gate=0.55)
    bassline(buzz, 144, PLAN[36:40], BUZZ_GALLOP, octave=2, vel=104, gate=0.55)
    bassline(sub, 0, PLAN, 'R---------------', octave=1, vel=100, gate=1.0)
    pad(drone, 0, PLAN, octave=4, vel=42, gate=0.99)

    # ---- mechanical ticking: a sparse high pulse arpeggio.
    tick_pat = [0, None, 2, None, 1, None, 2, 3, 0, None, 2, None, 1, 3, None, 2]
    arp(tick, 16, PLAN[4:16], tick_pat, step=0.25, octave=5, vel=58)
    arp(tick, 64, PLAN[16:24], tick_pat, step=0.25, octave=5, vel=64)
    arp(tick, 112, PLAN[28:36], tick_pat, step=0.25, octave=5, vel=60)
    arp(tick, 144, PLAN[36:40], tick_pat, step=0.25, octave=5, vel=58)

    # ---- percussion: syncopated metal hits, mechanical kick, 16th ghosts.
    drums(mt, 0, 4, METAL_SYNC, vel=84)
    drums(k, 0, 4, 'x.......x.......')
    for start, bars in ((16, 12), (112, 8), (144, 4)):
        drums(k, start, bars, KICK_MECH)
        drums(sn, start, bars, '....x.......x...')
        drums(hh, start, bars, HAT_GHOST, vel=66)
        drums(mt, start, bars, METAL_SYNC, vel=82)
    for start, bars in ((64, 8),):
        drums(k, start, bars, 'x.x.x.x.x.x.x.x.', vel=104)
        drums(sn, start, bars, '....x.......x..g')
        drums(hh, start, bars, HAT_GHOST, vel=72)
        drums(oh, start, bars, '..x...x...x...x.', vel=72)
        drums(mt, start, bars, '..x...x...x...x.', vel=88)
    drums(k, 96, 4, 'x.......x..x....')
    drums(tm, 96, 4, '....x..x..x.x.xx', note=48)
    drums(mt, 96, 4, METAL_SYNC, vel=90)
    for b in (0, 16, 64, 96, 112, 144, 156):
        cr.n(b, 64, 112, 3)
    for b in (15, 63, 95, 111, 143, 159):
        fill(tm, b, 1, 50, 94)

    # ---- lead: an original Phrygian motif, varied across the sections.
    A = ("C#5:1.5 D5:.5 E5:1 C#5:1 | D5:.5 E5:.5 F#5:1 E5:2 |"
         "C#5:.5 D5:.5 E5:.5 F#5:.5 G#5:1 A5:1 | G#5:1.5 F#5:.5 E5:2")
    B = ("A5:1 G#5:.5 A5:.5 B5:1.5 A5:.5 | G#5:1 F#5:.5 E5:.5 D5:2 |"
         "E5:.5 F#5:.5 G#5:.5 A5:.5 B5:2 | A5:1 G#5:1 F#5:1 E5:1")
    C1 = ("F#5:.75 F#5:.25 G#5:.5 A5:.5 C#6:1 B5:1 |"
          "A5:.75 G#5:.25 F#5:.5 E5:.5 F#5:2 |"
          "E5:.5 F#5:.5 G#5:.5 A5:.5 B5:1 C#6:1 |"
          "B5:1.5 A5:.5 G#5:1 F#5:1")
    C2 = ("C#6:2 B5:.5 A5:.5 G#5:1 | A5:2 G#5:1 F#5:1 |"
          "G#5:.75 A5:.25 B5:.5 C#6:.5 D6:1 C#6:1 | C#6:1.5 B5:.5 A5:2")
    O = ("C#5:1.5 D5:.5 E5:1 F#5:1 | G#5:1.5 F#5:.5 E5:1 D5:1 |"
         "C#5:2 D5:1 E5:1 | C#5:4")
    mel(lead, 16, A, 104)
    mel(lead, 32, B, 106)
    mel(lead, 48, A, 108)
    mel(lead, 64, C1, 108)
    mel(lead, 80, C2, 110)
    mel(lead, 96, "C#6:4 | D6:3 C#6:1 | G#5:2 A5:2 | F#5:4", 96, gate=0.99)
    mel(lead, 112, A, 108)
    mel(lead, 128, B, 110)
    mel(lead, 144, O, 108)

    harmonize(lead, harm, S, -2, 0.75, start=32, end=64)
    harmonize(lead, harm, S, -2, 0.7, start=80, end=96)
    harmonize(lead, harm, S, -2, 0.75, start=112, end=144)
    # Detuned ghost: a fifth/fourth shadow, deliberately unlike the stage cue.
    for (b, p, v, d) in list(lead.notes):
        if 64 <= b < 96 or b >= 112:
            ghost.n(b + 0.5, p - 12, v * 0.5, d)
            ghost.n(b + 0.25, p + 7, v * 0.35, d)
    return S


# ---------------------------------------------------------------- rendering
def _freq(midi: int) -> float:
    return 440.0 * 2.0 ** ((midi - 69) / 12.0)


def _adsr(dur, a, d, s, r):
    a = min(a, dur * 0.25)
    d = min(d, dur * 0.3)
    r = min(r, dur * 0.45)
    if a + d >= dur:
        a = d * 0.5
    return dsp.adsr(dur, a, d, s, r)


def _pitched(voice, midi, dur, vel, rng):
    f = _freq(midi)
    amp = (vel / 127.0) ** 1.35
    if voice in ('psg_buzz', 'psg_lead'):
        freq = dsp.const(f, dur)
        x = dsp.osc(freq, 'pulse', pw=0.25) + 0.25 * dsp.osc(freq * 2, 'pulse', pw=0.125)
        env = _adsr(dur, 0.004, 0.07, 0.55, 0.05)
        x = dsp.lowpass(dsp.saturate(x * env, 2.2), 2600)
    elif voice == 'tri_bass':
        x = dsp.osc(dsp.const(f, dur), 'tri')
        env = _adsr(dur, 0.006, 0.2, 0.72, 0.07)
        x = dsp.lowpass(x * env, 900)
    elif voice in ('pulse_pad', 'wav_pad'):
        x = dsp.supersaw(dsp.const(f, dur), voices=3, detune_cents=9, shape='saw')
        env = _adsr(dur, min(0.3, dur * 0.35), 0.2, 0.7, min(0.35, dur * 0.35))
        x = dsp.lowpass(x * env, 1600)
    elif voice in ('sid_detune', 'sid_arp', 'sid_saw_bass'):
        det = 22.0 if voice == 'sid_detune' else 6.0
        x = dsp.supersaw(dsp.const(f, dur), voices=3 if voice == 'sid_detune' else 1,
                         detune_cents=det, shape='saw')
        env = _adsr(dur, 0.006, 0.12, 0.55, 0.08)
        x = dsp.lowpass(x * env, 4200)
    elif voice in ('pulse_lead', 'pulse_lead12', 'pulse_lead25', 'pulse_harm',
                   'pulse_pluck', 'pulse_pluck12', 'pulse_stab', 'sid_pwm_lead'):
        pw = {'pulse_lead12': 0.25, 'pulse_lead25': 0.125, 'pulse_harm': 0.5,
              'pulse_pluck': 0.5, 'pulse_pluck12': 0.25, 'pulse_stab': 0.25}.get(voice, 0.5)
        x = dsp.osc(dsp.const(f, dur), 'pulse', pw=pw)
        env = _adsr(dur, 0.004, 0.1, 0.5, 0.06)
        x = dsp.lowpass(x * env, 5000)
    else:
        x = dsp.osc(dsp.const(f, dur), 'sine') * _adsr(dur, 0.005, 0.1, 0.6, 0.06)
    return x * amp


def _drum(voice, dur, vel, rng):
    amp = (vel / 127.0) ** 1.25
    if voice == 'kick':
        d = min(dur, 0.45)
        x = dsp.osc(dsp.exp_sweep(145, 42, d, 2.4), 'sine') * dsp.env_exp(d, 0.22, 0.001)
        x += dsp.noise(d, rng) * dsp.env_exp(d, 0.02, 0.0) * 0.12
        x = dsp.lowpass(x, 2200)
    elif voice == 'snare':
        d = min(dur, 0.34)
        tone = dsp.osc(dsp.const(188, d), 'sine') * dsp.env_exp(d, 0.09, 0.001)
        nz = dsp.bandpass(dsp.noise(d, rng), 1200, 7200) * dsp.env_exp(d, 0.14, 0.001)
        x = tone * 0.45 + nz * 0.85
    elif voice in ('hat', 'ohat'):
        d = min(dur, 0.22 if voice == 'hat' else 0.55)
        x = dsp.highpass(dsp.noise(d, rng), 6800) * dsp.env_exp(
            d, 0.03 if voice == 'hat' else 0.2, 0.0)
    elif voice == 'crash':
        d = min(dur, 1.8)
        x = dsp.highpass(dsp.noise(d, rng), 3400) * dsp.env_exp(d, 0.9, 0.0)
        for ratio in (1.7, 2.3, 3.1):
            x += 0.05 * dsp.osc(dsp.const(170 * ratio, d), 'square') * dsp.env_exp(d, 0.5, 0.0)
        x = dsp.lowpass(x, 12000)
    elif voice == 'tom':
        d = min(dur, 0.4)
        x = dsp.osc(dsp.exp_sweep(205, 88, d, 1.6), 'sine') * dsp.env_exp(d, 0.24, 0.001)
        x += dsp.noise(d, rng) * dsp.env_exp(d, 0.03, 0.0) * 0.12
    elif voice == 'metal':
        d = min(dur, 0.26)
        n = dsp.n_samples(d)
        t = np.arange(n) / dsp.SR
        base = dsp.osc(dsp.const(690, d), 'square') + 0.6 * dsp.osc(dsp.const(975, d), 'square')
        ring = 0.55 + 0.45 * np.sign(np.sin(2 * np.pi * 137.0 * t))
        x = (base * 0.35 + dsp.bandpass(dsp.noise(d, rng), 2400, 9000) * 0.9) * ring
        x *= dsp.env_exp(d, 0.085, 0.0)
    else:
        d = min(dur, 0.2)
        x = dsp.noise(d, rng) * dsp.env_exp(d, 0.06, 0.0)
    return np.tanh(x * 1.8) * amp


def _pan(pan):
    p = (max(-1.0, min(1.0, pan)) + 1.0) * np.pi / 4.0
    return np.cos(p), np.sin(p)


def render_score(score: Score):
    spb = 60.0 / score.bpm
    loop_n = int(round(score.beats * spb * dsp.SR))
    total = loop_n * 2 + dsp.n_samples(TAIL_S)
    left = np.zeros(total)
    right = np.zeros(total)
    for part in score.parts:
        rng = np.random.default_rng(zlib.crc32((LOOP_ID + ':' + part.name).encode('utf-8')))
        mono = np.zeros(total)
        gain = 10.0 ** (part.gain_db / 20.0)
        gl, gr = _pan(part.pan)
        for (beat, midi, vel, dur) in part.notes:
            start = int(round(beat * spb * dsp.SR))
            seconds = max(0.02, dur * spb)
            if part.voice in ('kick', 'snare', 'hat', 'ohat', 'crash', 'tom', 'metal'):
                sig = _drum(part.voice, seconds, vel, rng)
            else:
                sig = _pitched(part.voice, midi, seconds, vel, rng)
            for pos in (start, start + loop_n):
                if pos >= total:
                    continue
                n = min(len(sig), total - pos)
                mono[pos:pos + n] += sig[:n]
        left += mono * (gain * gl)
        right += mono * (gain * gr)
    # One shared room: its tails bleed from pass one into the loop start.
    left = dsp.reverb(left, size=1.0, decay=1.5, mix=0.18, damp=5200.0)
    right = dsp.reverb(right, size=1.0, decay=1.5, mix=0.18, damp=5200.0)
    left = dsp.highpass(left, 25.0)
    right = dsp.highpass(right, 25.0)
    loop_l = left[loop_n:2 * loop_n].copy()
    loop_r = right[loop_n:2 * loop_n].copy()
    # Circular seam crossfade: blend the true pre-loop audio into the start.
    fade = min(dsp.n_samples(SEAM_FADE_S), loop_n // 4)
    w = 0.5 - 0.5 * np.cos(np.linspace(0.0, np.pi, fade))
    loop_l[:fade] = left[loop_n - fade:loop_n] * (1.0 - w) + loop_l[:fade] * w
    loop_r[:fade] = right[loop_n - fade:loop_n] * (1.0 - w) + loop_r[:fade] * w
    return _master(loop_l, loop_r)


def _master(left, right):
    rms = np.sqrt(0.5 * (np.mean(left * left) + np.mean(right * right)) + 1e-12)
    g = 10.0 ** (TARGET_RMS_DB / 20.0) / rms
    left *= g
    right *= g
    peak = max(np.abs(left).max(), np.abs(right).max())
    if peak > PEAK_CEIL:
        left = dsp.soft_limit(left, PEAK_CEIL)
        right = dsp.soft_limit(right, PEAK_CEIL)
    peak = max(np.abs(left).max(), np.abs(right).max())
    if peak > 0.891:
        s = 0.89 / peak
        left *= s
        right *= s
    return left, right


def encode(left, right, path):
    pcm = (np.clip(np.stack([left, right], axis=1), -1.0, 1.0) * 32767.0).astype(np.int16)
    with tempfile.TemporaryDirectory() as tmp:
        wav = os.path.join(tmp, 'in.wav')
        wavfile.write(wav, dsp.SR, pcm)
        subprocess.run([FFMPEG, '-y', '-loglevel', 'error', '-i', wav, '-ar', str(dsp.SR),
                        '-ac', '2', '-c:a', 'libvorbis', '-q:a', '5',
                        '-fflags', '+bitexact', '-flags:a', '+bitexact',
                        '-map_metadata', '-1', path], check=True)


def main():
    ap = argparse.ArgumentParser(description=__doc__.split('\n')[0])
    ap.add_argument('--midi', help='folder to write boss_biomech.mid into')
    ap.add_argument('--render', help='write a 44.1 kHz stereo Vorbis OGG here')
    ap.add_argument('--list', action='store_true')
    args = ap.parse_args()
    score = boss_l5()
    if args.list or (not args.midi and not args.render):
        print('%-14s %-20s %3.0f bpm %3d bars %6.2f s' %
              (score.id, score.title, score.bpm, score.bars, score.seconds()))
    if args.midi:
        os.makedirs(args.midi, exist_ok=True)
        write_midi(score, os.path.join(args.midi, score.id + '.mid'))
        print('midi -> %s' % os.path.join(args.midi, score.id + '.mid'))
    if args.render:
        os.makedirs(os.path.dirname(os.path.abspath(args.render)), exist_ok=True)
        left, right = render_score(score)
        encode(left, right, args.render)
        rms = 20.0 * np.log10(np.sqrt(0.5 * (np.mean(left ** 2) + np.mean(right ** 2))) + 1e-12)
        peak = 20.0 * np.log10(max(np.abs(left).max(), np.abs(right).max()) + 1e-12)
        print('render -> %s  %.1f s  RMS %.1f dB  peak %.1f dB  %.2f MB'
              % (args.render, len(left) / dsp.SR, rms, peak, os.path.getsize(args.render) / 1e6))


if __name__ == '__main__':
    main()
