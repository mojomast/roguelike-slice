#!/usr/bin/env python3
"""Boss music for level 3, "Vein Choir": an original blood/flesh fight loop.

The score is written as code with the same small helpers as
`tools/music/capsule_score.py` (imported, never edited): a 126 BPM, 40-bar
Phrygian loop with a heartbeat kick, a low detuned growling bass, minor-second
stabs, wet bitcrushed noise and an eerie choir-like pad.

The external chip renderer is not used here. The loop is rendered with the repo's own sound
toolkit (`tools/sfx/dsp.py`, numpy + scipy): two passes are synthesized, the
exact loop length is cut from the second pass so tails ring into the loop
start, the seam is crossfaded over 20 ms, the mix is levelled to about
-15 dBFS RMS with the peak under -1 dBFS, and it is encoded 44.1 kHz stereo
Vorbis q5 (ffmpeg/libvorbis).

    python3 tools/music/boss_l3_score.py --midi assets/music/midi
    python3 tools/music/boss_l3_score.py --render assets/music/boss_blood_flesh.ogg

The MIDI export only needs the Python standard library. Rendering additionally
needs numpy and scipy. The whole cue is original: no quoted melody, samples,
soundfonts or downloaded material. Fixed seeds make the render deterministic.
"""
import argparse
import os
import subprocess
import sys
import tempfile
import zlib

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
sys.path.insert(0, HERE)

from capsule_score import (  # noqa: E402
    Score, mel, arp, bassline, drums, pad, harmonize, swing, fill, write_midi, chord,
)

# ---------------------------------------------------------------- musical data
CUE_ID = 'boss_blood_flesh'
TITLE = 'Vein Choir'
BPM = 126
BARS = 40
BPB = 4
KEY = 'D'
SCALE = 'phrygian'
STYLE = 'blood_flesh'

# Section progressions (one chord per bar). Counts: 4 + 12 + 12 + 8 + 4 = 40.
INTRO = ['Dm'] * 4
A = ['Dm', 'Eb', 'Dm', 'C'] * 3
B = ['Bb', 'C', 'Dm', 'Eb'] * 3
C = ['Gm', 'Eb', 'Bb', 'C'] * 2
OUTRO = ['Dm', 'Dm', 'Eb', 'Dm']
PLAN = INTRO + A + B + C + OUTRO

# Render targets.
LOOP_SECONDS = BARS * BPB * 60.0 / BPM
SEAM_FADE = 0.020
TARGET_RMS_DB = -15.0
PEAK_CEILING = 10.0 ** (-1.0 / 20.0)  # -1 dBFS
SAMPLE_RATE = 44100
OGG_QUALITY = 5
OGG_MAX_BYTES = 2500000


def cluster_stabs(part, start, chords, offsets, octave=3, vel=84):
    """Dissonant minor-second jabs: root/root+1 and fifth/fifth+1 together."""
    b = float(start)
    for sym in chords:
        tones = chord(sym, octave)
        root = tones[0]
        fifth = tones[2] if len(tones) > 2 else root + 7
        for off in offsets:
            for p in (root, root + 1, fifth, fifth + 1):
                part.n(b + off, p, vel, 0.30)
            part.n(b + off, root + 12, vel - 18, 0.30)
        b += 4.0
    return b


def boss_l3():
    """Return the 40-bar Vein Choir boss loop as a Score."""
    S = Score(CUE_ID, TITLE, BPM, BARS, key=KEY, scale=SCALE, style=STYLE, event='boss')

    choir = S.part('Choir', 'wav_pad', 0.0, -1.0)
    high = S.part('ChoirHigh', 'wav_pad', 0.18, -6.0)
    growl = S.part('Growl', 'sid_saw_bass', -0.05, 0.0)
    ghost = S.part('GrowlGhost', 'sid_detune', 0.08, -5.0)
    sub = S.part('Sub', 'tri_bass', 0.0, -3.0)
    stab = S.part('Stabs', 'pulse_stab', -0.22, -4.0)
    vein = S.part('VeinArp', 'sid_arp', 0.30, -6.0)
    wail = S.part('Wail', 'sid_detune', 0.12, -2.0)
    wail_low = S.part('WailLow', 'sid_detune', -0.25, -7.0)
    kick = S.part('Heartbeat', 'kick', 0.0, 1.0)
    wet = S.part('WetNoise', 'snare', 0.15, -3.0)
    bit = S.part('BitNoise', 'metal', -0.15, -6.0)
    tom = S.part('Tom', 'tom', -0.10, -2.0)
    crash = S.part('Crash', 'crash', -0.20, -4.0)

    # Eerie choir: low and high voices on every bar.
    pad(choir, 0, PLAN, octave=4, vel=52, gate=0.99)
    pad(high, 16, PLAN[4:], octave=5, vel=34, gate=0.99)

    # Growling bass: a different rhythm per section, doubled by a detuned ghost.
    bassline(growl, 0, INTRO, 'R-------R-------', octave=2, vel=104, gate=0.92)
    bassline(growl, 16, A, 'RR.RR.R.RR.RR.RR', octave=2, vel=112, gate=0.90)
    bassline(growl, 64, B, 'R-R-R-R-R-R-R-R-', octave=2, vel=108, gate=0.94)
    bassline(growl, 112, C, 'RR.RR.R.RR.RR.RR', octave=2, vel=112, gate=0.90)
    bassline(growl, 144, OUTRO, 'R-------R-R-----', octave=2, vel=114, gate=0.94)
    bassline(sub, 0, PLAN, 'R---------------', octave=1, vel=92, gate=0.99)
    for (b, p, v, d) in list(growl.notes):
        ghost.n(b, p, v * 0.6, d)

    # Minor-second stabs on the offbeats.
    cluster_stabs(stab, 16, A, [1.5, 3.5], octave=3, vel=80)
    cluster_stabs(stab, 64, B, [0.75, 1.75, 3.5], octave=3, vel=84)
    cluster_stabs(stab, 112, C, [1.5, 3.75], octave=3, vel=78)
    cluster_stabs(stab, 144, OUTRO, [1.5], octave=3, vel=88)

    # High vein arp in the C section.
    arp(vein, 112, C, [0, None, 1, None, 2, None, 1, None], step=0.5, octave=5, vel=60, gate=0.7)

    # Wailing detuned motif over B and the outro.
    W = ("D5:2 Eb5:1 D5:1 | C5:2 Bb4:1 A4:1 | Bb4:2 A4:1 G4:1 | A4:2.5 D5:1.5")
    mel(wail, 64, W, 96, gate=0.96)
    mel(wail, 80, W, 100, gate=0.96)
    mel(wail, 96, W, 102, gate=0.96)
    harmonize(wail, wail_low, S, -2, 0.70, start=80, end=112)
    mel(wail, 112, "A5:4 | G5:4 | F5:4 | Eb5:4 | D5:2 Eb5:2 | D5:4 | A4:4 | D5:4", 88, gate=0.98)
    mel(wail, 144, W, 104, gate=0.96)
    harmonize(wail, wail_low, S, -2, 0.65, start=144, end=160)

    # Heartbeat: lub-dub pairs on beats 0/0.75 and 2/2.75 of every bar.
    drums(kick, 0, BARS, 'X..x....X..x....', step=0.25, vel=104, dur=0.22)
    drums(wet, 0, 4, '....g.......g...', vel=64)
    drums(wet, 16, 12, '....x..g....x..g', vel=84)
    drums(wet, 64, 12, '..g.x....g..x..g', vel=88)
    drums(wet, 112, 8, '....x.......x...', vel=90)
    drums(wet, 144, 4, 'X...x...X...x...', vel=96)
    drums(bit, 16, 12, 'x.g.x.g.x.g.x.g.', vel=58)
    drums(bit, 64, 12, 'x.x.g.x.x.x.g.x.', vel=62)
    drums(bit, 112, 8, 'x.g.x.g.x.g.x.g.', vel=64)
    swing(bit, 0.58, 0.5)

    for b in (15, 63, 111, 143, 159):
        fill(tom, b, 1, 52, 96)
    for b in (0, 16, 64, 112, 144):
        crash.n(b, 64, 108, 2.5)
    return S


# ---------------------------------------------------------------- synthesis
def _hz(midi_pitch):
    return 440.0 * 2.0 ** ((midi_pitch - 69) / 12.0)


def _amp(vel):
    return (max(1, min(127, int(vel))) / 127.0) ** 1.4


def _release(dur):
    return max(0.03, min(0.18, dur * 0.3))


def _synth_pulse(dsp, np, freq, dur, vel, rng, pw=0.25, short=False):
    f = dsp.const(freq, dur)
    if short:
        env = dsp.env_exp(dur, max(0.05, dur * 0.35), 0.002)
    else:
        env = dsp.adsr(dur, 0.005, 0.06, 0.80, _release(dur))
    x = dsp.osc(f, 'pulse', pw=pw) * env
    return x * _amp(vel)


def _synth_saw_bass(dsp, np, freq, dur, vel, rng):
    f = dsp.const(freq, dur)
    x = dsp.osc(f, 'saw') * 0.80 + dsp.osc(f * 0.5, 'sine') * 0.35
    x = dsp.lowpass(x, 620)
    x = dsp.saturate(x, 1.6)
    env = dsp.adsr(dur, 0.008, 0.10, 0.86, _release(dur))
    return x * env * _amp(vel)


def _synth_detune(dsp, np, freq, dur, vel, rng):
    f = dsp.const(freq, dur) * dsp.lfo(dur, 4.7, 0.0035)
    x = dsp.supersaw(f, voices=3, detune_cents=9.0, shape='saw')
    x = dsp.lowpass(x, 1500)
    x = dsp.saturate(x, 1.4)
    env = dsp.adsr(dur, 0.02, 0.10, 0.82, _release(dur))
    return x * env * _amp(vel)


def _synth_choir(dsp, np, freq, dur, vel, rng):
    vibrato = dsp.lfo(dur, 4.2, 0.006)
    f = dsp.const(freq, dur) * vibrato
    saw = dsp.supersaw(f, voices=3, detune_cents=16.0, shape='saw')
    body = (0.60 * dsp.bandpass(saw, 250.0, 900.0)
            + 0.35 * dsp.bandpass(saw, 900.0, 2400.0)
            + 0.15 * saw)
    body = dsp.lowpass(body, 2600.0)
    body += dsp.osc(f, 'sine') * 0.12 + dsp.osc(f * 2.0, 'sine') * 0.06
    body += dsp.noise(dur, rng, 'pink') * 0.02
    env = dsp.adsr(dur, 0.35, 0.15, 0.75, min(0.60, dur * 0.4))
    return body * env * _amp(vel)


def _synth_kick(dsp, np, freq, dur, vel, rng):
    d = min(max(dur, 0.12), 0.45)
    sweep = dsp.exp_sweep(135.0, 42.0, d, curve=0.65)
    body = dsp.osc(sweep, 'sine') * dsp.env_exp(d, d * 0.55, 0.001)
    click = dsp.highpass(dsp.noise(0.012, rng), 1500.0) * dsp.env_exp(0.012, 0.008)
    click = np.pad(click, (0, max(0, len(body) - len(click))))[:len(body)]
    return (body + click * 0.25) * _amp(vel)


def _synth_snare(dsp, np, freq, dur, vel, rng):
    d = min(max(dur, 0.08), 0.35)
    noise = dsp.bandpass(dsp.noise(d, rng, 'pink'), 900.0, 8000.0)
    noise *= dsp.env_exp(d, d * 0.55, 0.001)
    tone = dsp.osc(dsp.const(185.0, d), 'sine') * dsp.env_exp(d, d * 0.25, 0.001)
    return (noise * 0.9 + tone * 0.25) * _amp(vel)


def _synth_metal(dsp, np, freq, dur, vel, rng):
    d = min(max(dur, 0.05), 0.22)
    x = dsp.noise(d, rng, 'white')
    x = dsp.bitcrush(x, bits=5, hold=2)
    x = dsp.bandpass(x, 1800.0, 9000.0)
    x *= dsp.env_exp(d, d * 0.45, 0.001)
    return x * 1.6 * _amp(vel)


def _synth_hat(dsp, np, freq, dur, vel, rng):
    d = min(max(dur, 0.03), 0.09)
    x = dsp.highpass(dsp.noise(d, rng, 'white'), 7000.0)
    x *= dsp.env_exp(d, d * 0.5, 0.001)
    return x * _amp(vel)


def _synth_tom(dsp, np, freq, dur, vel, rng):
    d = min(max(dur, 0.10), 0.35)
    f = max(70.0, min(320.0, freq if freq > 0.0 else 160.0))
    sweep = dsp.exp_sweep(f * 1.8, f * 0.55, d, curve=0.7)
    x = dsp.osc(sweep, 'sine') * dsp.env_exp(d, d * 0.6, 0.001)
    x += dsp.noise(d, rng) * 0.08 * dsp.env_exp(d, 0.02, 0.001)
    return x * _amp(vel)


def _synth_crash(dsp, np, freq, dur, vel, rng):
    d = min(max(dur, 0.35), 1.6)
    x = dsp.highpass(dsp.noise(d, rng, 'white'), 2800.0)
    x *= dsp.env_exp(d, d * 0.5, 0.001)
    return x * 0.7 * _amp(vel)


VOICES = {
    'pulse_lead': lambda d, n, f, u, v, r: _synth_pulse(d, n, f, u, v, r, pw=0.25),
    'pulse_lead25': lambda d, n, f, u, v, r: _synth_pulse(d, n, f, u, v, r, pw=0.25),
    'pulse_lead12': lambda d, n, f, u, v, r: _synth_pulse(d, n, f, u, v, r, pw=0.125),
    'pulse_harm': lambda d, n, f, u, v, r: _synth_pulse(d, n, f, u, v, r, pw=0.25),
    'pulse_pluck': lambda d, n, f, u, v, r: _synth_pulse(d, n, f, u, v, r, pw=0.125, short=True),
    'pulse_pluck12': lambda d, n, f, u, v, r: _synth_pulse(d, n, f, u, v, r, pw=0.125, short=True),
    'pulse_stab': lambda d, n, f, u, v, r: _synth_pulse(d, n, f, u, v, r, pw=0.20, short=True),
    'sid_arp': lambda d, n, f, u, v, r: _synth_pulse(d, n, f, u, v, r, pw=0.125, short=True),
    'sid_saw_bass': _synth_saw_bass,
    'sid_pulse_bass': _synth_pulse,
    'sid_detune': _synth_detune,
    'tri_bass': _synth_saw_bass,
    'tri_lead': _synth_pulse,
    'psg_buzz': _synth_pulse,
    'wav_pad': _synth_choir,
    'wav_air': _synth_choir,
    'fm_bell': _synth_pulse,
    'kick': _synth_kick,
    'snare': _synth_snare,
    'metal': _synth_metal,
    'hat': _synth_hat,
    'ohat': _synth_hat,
    'tom': _synth_tom,
    'crash': _synth_crash,
}


def _instrument(dsp, np, voice, freq, dur, vel, rng):
    fn = VOICES.get(voice)
    if fn is None:
        fn = _synth_pulse
    if voice == 'sid_pulse_bass':
        return fn(dsp, np, freq, dur, vel, rng, pw=0.5, short=True)
    if voice in ('tri_lead', 'psg_buzz'):
        return fn(dsp, np, freq, dur, vel, rng, pw=0.5)
    return fn(dsp, np, freq, dur, vel, rng)


def render_ogg(score, out_path):
    """Render the loop twice, cut the exact loop, crossfade the seam, master,
    and encode stereo Vorbis. Returns a small stats dict."""
    import numpy as np  # noqa: F401  (imported here so --midi needs only stdlib)
    sys.path.insert(0, os.path.join(ROOT, 'tools', 'sfx'))
    import dsp

    sr = dsp.SR
    loop_n = int(round(score.seconds() * sr))
    tail_n = int(2.0 * sr)
    total_n = 2 * loop_n + tail_n
    beats_per_second = score.bpm / 60.0
    mix = np.zeros((total_n, 2), dtype=np.float64)

    for part in score.parts:
        mono = np.zeros(total_n, dtype=np.float64)
        for i, (beat, pitch, vel, dur_beats) in enumerate(part.notes):
            dur = max(0.03, dur_beats / beats_per_second)
            freq = _hz(pitch)
            start_n = int(round(beat / beats_per_second * sr))
            if start_n >= total_n:
                continue
            seed = zlib.crc32(('%s|%s|%d' % (score.id, part.name, i)).encode('utf-8'))
            for pass_start in (0, loop_n):
                rng = np.random.default_rng(seed)
                sig = _instrument(dsp, np, part.voice, freq, dur, vel, rng)
                at = start_n + pass_start
                if at >= total_n:
                    continue
                end = min(total_n, at + len(sig))
                mono[at:end] += sig[:end - at]
        gain = 10.0 ** (part.gain_db / 20.0)
        angle = (max(-1.0, min(1.0, part.pan)) + 1.0) * (np.pi / 4.0)
        mix[:, 0] += mono * gain * np.cos(angle)
        mix[:, 1] += mono * gain * np.sin(angle)

    loop = mix[loop_n:loop_n + loop_n].copy()
    # Crossfade the loop start into the real audio just before the loop point.
    fade = max(1, int(round(SEAM_FADE * sr)))
    fade = min(fade, loop_n // 4)
    if fade > 1:
        w = np.linspace(0.0, 1.0, fade)[:, None]
        loop[:fade] = mix[loop_n - fade:loop_n] * (1.0 - w) + loop[:fade] * w

    flat = loop.reshape(-1)
    flat[:] = dsp.highpass(flat, 25.0)
    rms = float(np.sqrt(np.mean(flat * flat)) + 1e-12)
    loop *= 10.0 ** ((TARGET_RMS_DB - 20.0 * np.log10(rms)) / 20.0)
    loop = dsp.soft_limit(loop, ceiling=PEAK_CEILING)
    peak = float(np.abs(loop).max())
    if peak > PEAK_CEILING:
        loop *= PEAK_CEILING / peak

    rms_db = 20.0 * np.log10(np.sqrt(np.mean(loop * loop)) + 1e-12)
    peak_db = 20.0 * np.log10(float(np.abs(loop).max()) + 1e-12)
    pcm = (np.clip(loop, -1.0, 1.0) * 32767.0).astype('<i2')
    os.makedirs(os.path.dirname(os.path.abspath(out_path)) or '.', exist_ok=True)
    with tempfile.TemporaryDirectory() as tmp:
        wav = os.path.join(tmp, 'loop.wav')
        from scipy.io import wavfile
        wavfile.write(wav, sr, pcm)
        subprocess.run([
            'ffmpeg', '-y', '-loglevel', 'error', '-i', wav,
            '-ar', str(sr), '-ac', '2', '-c:a', 'libvorbis', '-q:a', str(OGG_QUALITY),
            '-fflags', '+bitexact', '-flags:a', '+bitexact', '-map_metadata', '-1', out_path,
        ], check=True)
    size = os.path.getsize(out_path)
    if size > OGG_MAX_BYTES:
        sys.exit('rendered OGG is %.2f MB, over the %.1f MB budget'
                 % (size / 1e6, OGG_MAX_BYTES / 1e6))
    return {
        'seconds': loop_n / float(sr),
        'rms_db': rms_db,
        'peak_db': peak_db,
        'bytes': size,
    }


def main():
    ap = argparse.ArgumentParser(description=__doc__.split('\n')[0])
    ap.add_argument('--midi', help='folder to write %s.mid into' % CUE_ID)
    ap.add_argument('--render', help='write the rendered loop to this .ogg path')
    ap.add_argument('--list', action='store_true', help='print the cue summary')
    args = ap.parse_args()

    score = boss_l3()
    if args.list or (not args.midi and not args.render):
        print('%-20s %-12s %3d bpm %2d bars %7.2f s  %s/%s'
              % (score.id, score.title, score.bpm, score.bars, score.seconds(), score.key, score.scale))
    if args.midi:
        os.makedirs(args.midi, exist_ok=True)
        path = os.path.join(args.midi, score.id + '.mid')
        write_midi(score, path)
        print('midi   -> %s' % path)
    if args.render:
        stats = render_ogg(score, args.render)
        print('ogg    -> %s  %.2f s  rms %.1f dB  peak %.1f dB  %.0f KB'
              % (args.render, stats['seconds'], stats['rms_db'], stats['peak_db'],
                 stats['bytes'] / 1024.0))


if __name__ == '__main__':
    main()
