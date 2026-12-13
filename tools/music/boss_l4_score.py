"""Level 4 boss loop: "Ink & Bounce" boss theme (toon cel).

An original cue composed for MUS-BOSS-L4: a cartoony villain chase in F major at
176 BPM, 36 bars. Oom-pah bass on the offbeats, swung pulse stabs, a xylophone /
bell lead, and slide-whistle glissandi at the section joints. It shares no
material with the shared boss loop ("Core Warden") or the level's stage loop.

The score itself is pure standard library, like capsule_score.py, so `--midi`
works anywhere. `--render` needs numpy; it synthesises every part from the
Score's notes with chip-style voices (pulse, triangle, bell partials, noise
drums) and encodes 44.1 kHz stereo Vorbis with ffmpeg/libvorbis.

    python3 tools/music/boss_l4_score.py --midi assets/music/midi
    python3 tools/music/boss_l4_score.py --render assets/music/boss_toon_cel.ogg

Renders are deterministic (fixed seed). The loop is rendered with a 2 s tail
that is folded back into the loop start, then the seam is crossfaded over 20 ms,
so the file loops seamlessly.
"""
import argparse
import os
import struct
import sys
import tempfile
import wave

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)

from capsule_score import Score, mel, arp, bassline, drums, pad, harmonize, swing, fill, write_midi, chord, pitch  # noqa: E402

try:
    import numpy as np
except ImportError:  # --midi still works without numpy
    np = None

SR = 44100
TAIL_SECONDS = 2.0
SEAM_SECONDS = 0.02
SEED = 0xB0554C
LOUDNESS_RMS_DB = -15.0
PEAK_CEILING = 10.0 ** (-1.3 / 20.0)
SOFT_DRIVE = 1.35

# Per-voice note tail (s) so percussive voices ring past their written length.
VOICE_TAIL = {'fm_bell': 0.45, 'pulse_stab': 0.08, 'crash': 0.9, 'kick': 0.18,
              'snare': 0.25, 'hat': 0.06, 'tom': 0.3, 'metal': 0.12}
DRUM_VOICES = {'kick', 'snare', 'hat', 'ohat', 'crash', 'tom', 'metal'}


def boss_l4():
    S = Score('boss_toon_cel', 'Ink & Bounce (Boss)', 176, 36, key='F', scale='major',
              style='toon_cel', event='boss')
    lead = S.part('Lead', 'pulse_lead12', 0.1)
    harm = S.part('Harmony', 'pulse_harm', -0.3, -3)
    xylo = S.part('Xylo', 'fm_bell', 0.35, -2)
    stab = S.part('Stabs', 'pulse_stab', -0.35, -6)
    bass = S.part('Bass', 'tri_bass')
    slide = S.part('Slide', 'psg_lead', 0.2, -5)
    padp = S.part('Pad', 'wav_pad', 0.0, -8)
    k = S.part('Kick', 'kick')
    sn = S.part('Snare', 'snare')
    hh = S.part('Hat', 'hat', 0.2, -3)
    mt = S.part('Rim', 'metal', -0.2, -8)
    tm = S.part('Tom', 'tom', 0.0, -2)
    cr = S.part('Crash', 'crash', -0.2, -3)

    # 36 bars: 4 intro, 8 A, 8 B, 4 break, 8 A', 4 turnaround.
    intro = ['F', 'C7', 'F', 'C7']
    A = ['F', 'C7', 'F', 'C7', 'Bb', 'F', 'Gm', 'C7']
    B = ['Dm', 'A7', 'Dm', 'Bb', 'Gm', 'C7', 'F', 'C7']
    brk = ['F', 'Bdim', 'F', 'C7']
    outro = ['Bb', 'Bdim', 'F', 'C7']
    plan = intro + A + B + brk + A + outro
    assert len(plan) == S.bars, 'one chord per bar'

    # Bouncy oom-pah: root, octave, fifth, octave; long notes in the intro.
    bassline(bass, 0, intro, 'R-------5-------', vel=108, gate=0.55)
    bassline(bass, 16, A + B + brk, 'R---O---5---O---', vel=110, gate=0.5)
    bassline(bass, 96, A, 'R---O---5---O---', vel=112, gate=0.5)
    bassline(bass, 128, outro, 'R---O---5---O--3', vel=110, gate=0.5)

    # Offbeat chord stabs, the oom-pah's other half.
    for i, sym in enumerate(plan):
        if i < 4:
            continue
        for off in (1, 3):
            for p in chord(sym, 4)[:3]:
                stab.n(i * 4 + off, p, 78 if i < 96 else 82, 0.4)
    pad(padp, 48, B, octave=4, vel=44)
    pad(padp, 80, brk, octave=4, vel=38)
    pad(padp, 128, outro, octave=4, vel=42)

    # Drums: two-step kick, snare on 2 and 4 with a ghost, swung hats, rim clicks.
    drums(k, 0, 4, 'x.......x.......')
    drums(k, 16, 32, 'x.......x.......')
    drums(k, 4, 3, 'x.......x.......')
    drums(sn, 16, 32, '....X.......X..g')
    drums(hh, 0, 36, '..x...x...x...x.')
    drums(mt, 48, 8, 'x...x.......x...', vel=62)
    drums(mt, 80, 4, 'x...x...x...x...', vel=70)
    for b in (0, 16, 48, 80, 96, 128):
        cr.n(b, 64, 104, 2.5)
    for b in (15, 47, 79, 95, 127, 143):
        fill(tm, b, 1, 50, 88)

    TA = ("C5:.5 F5:.5 A5:.5 C6:.5 A5:1 G5:.5 E5:.5 | E5:.5 G5:.5 C6:.5 E6:.5 D6:1 C6:.5 Bb5:.5 |"
          "A5:.5 C6:.5 F6:1 E6:.5 D6:.5 C6:1 | Bb5:.5 A5:.5 G5:.5 E5:.5 G5:1 Bb5:1 |"
          "D6:.5 F6:.5 D6:.5 Bb5:.5 F5:1 D5:1 | C5:.5 F5:.5 A5:.5 C6:.5 F6:1.5 E6:.5 |"
          "D6:.5 Bb5:.5 G5:.5 Bb5:.5 D6:1 G5:1 | E6:.5 D6:.5 C6:.5 Bb5:.5 G5:1 E5:1")
    TB = ("D5:.75 E5:.25 F5:.5 A5:.5 D6:1 A5:1 | C#6:1 E6:1 G6:1 E6:.5 C#6:.5 |"
          "D6:.5 F6:.5 E6:.5 D6:.5 A5:1 F5:1 | Bb5:.5 D6:.5 F6:.5 D6:.5 Bb5:1 F5:1 |"
          "G5:.5 Bb5:.5 D6:.5 G6:1 F6:.5 D6:.5 Bb5:.5 | E6:1.5 D6:.5 C6:.5 Bb5:.5 G5:1 |"
          "A5:.5 C6:.5 F6:1 E6:1 D6:1 | C6:.5 E6:.5 G6:.5 E6:.5 C6:2")
    TBR = ("C6:.5 r:.5 A5:.5 r:.5 F5:.5 r:.5 A5:.5 r:.5 | B5:.5 r:.5 F5:.5 r:.5 D5:.5 r:.5 F5:.5 r:.5 |"
           "C6:.5 F6:.5 A5:.5 C6:.5 F5:1 r:1 | E6:.5 r:.5 C6:.5 r:.5 Bb5:.5 r:.5 G5:1")
    TO = ("Bb5:.5 D6:.5 F6:.5 Bb5:.5 D6:1 F6:1 | B5:.5 F6:.5 D6:.5 B5:.5 F5:1 D5:1 |"
          "C6:.5 A5:.5 F5:.5 A5:.5 C6:1 F6:1 | E6:.5 G6:.5 E6:.5 C6:.5 Bb5:.5 G5:.5 E5:1")

    mel(lead, 16, TA, 100, gate=0.72)
    mel(lead, 48, TB, 100, gate=0.72)
    mel(xylo, 16, TA, 86, gate=0.55, octave=1)
    mel(xylo, 48, TB, 82, gate=0.55)
    mel(xylo, 80, TBR, 88, gate=0.6)
    mel(lead, 80, TBR, 92, gate=0.6)
    mel(lead, 96, TA, 104, gate=0.72)
    mel(lead, 128, TO, 104, gate=0.72)
    mel(xylo, 96, TA, 90, gate=0.55, octave=1)
    mel(xylo, 128, TO, 88, gate=0.55, octave=1)
    harmonize(lead, harm, S, -2, 0.75, start=96, end=128)
    harmonize(lead, harm, S, 2, 0.7, start=128, end=144)

    # Slide-whistle glissandi: intro rise, two drops, outro lift. The renderer
    # glides from each note's pitch to the next for this part.
    mel(slide, 0, "C5:1 E5:1 G5:1 C6:1", 82, gate=1.0)
    mel(slide, 44, "C6:.25 B5:.25 A5:.25 G5:.25 F5:.5 E5:.5 C5:2", 80, gate=1.0)
    mel(slide, 78, "C6:.25 B5:.25 A5:.25 G5:.25 F5:.5 E5:.5 D5:1", 80, gate=1.0)
    mel(slide, 140, "F5:.5 A5:.5 C6:.5 E6:.5 G6:1 F6:1", 82, gate=1.0)

    for p in (lead, harm, stab, bass, hh, sn, mt, xylo):
        swing(p, 0.62)
    return S


# ---------------------------------------------------------------- synthesis
def _hz(midi):
    return 440.0 * 2.0 ** ((midi - 69) / 12.0)


def _env(n, attack, decay, sustain, release):
    """Interpolated ADSR over n samples, release ends at exactly 0."""
    t = np.arange(n) / SR
    dur = max(n / SR, 1e-4)
    pts_t = [0.0, attack, attack + decay, max(attack + decay, dur - release), dur]
    pts_v = [0.0, 1.0, sustain, sustain, 0.0]
    return np.interp(t, pts_t, pts_v)


def _pulse(hz, dur, duty, harmonics=18):
    n = max(1, int(round(dur * SR)))
    t = np.arange(n) / SR
    out = np.zeros(n)
    for harm in range(1, harmonics + 1):
        f = hz * harm
        if f >= SR * 0.45:
            break
        amp = (2.0 / (harm * np.pi)) * np.sin(np.pi * harm * duty)
        out += amp * np.sin(2.0 * np.pi * f * t)
    return out


def _tri(hz, dur, harmonics=11):
    n = max(1, int(round(dur * SR)))
    t = np.arange(n) / SR
    out = np.zeros(n)
    for harm in range(1, harmonics + 1, 2):
        f = hz * harm
        if f >= SR * 0.45:
            break
        sign = -1.0 if (harm // 2) % 2 else 1.0
        out += sign * np.sin(2.0 * np.pi * f * t) / (harm * harm)
    return out * (8.0 / (np.pi ** 2))


def _saw(hz, dur, harmonics=14):
    n = max(1, int(round(dur * SR)))
    t = np.arange(n) / SR
    out = np.zeros(n)
    for harm in range(1, harmonics + 1):
        f = hz * harm
        if f >= SR * 0.45:
            break
        out += np.sin(2.0 * np.pi * f * t) / harm
    return out * (2.0 / np.pi)


def _bell(hz, dur):
    n = max(1, int(round(dur * SR)))
    t = np.arange(n) / SR
    out = np.zeros(n)
    for i, (ratio, amp) in enumerate(((1.0, 1.0), (2.0, 0.5), (3.01, 0.28), (4.2, 0.12))):
        decay = max(dur * 0.5 / (1.0 + 0.6 * i), 0.03)
        out += amp * np.sin(2.0 * np.pi * hz * ratio * t) * np.exp(-6.9 * t / decay)
    a = max(1, int(0.002 * SR))
    out[:a] *= np.linspace(0.0, 1.0, a)
    return out


def _fft_highpass(x, fc):
    spec = np.fft.rfft(x)
    f = np.fft.rfftfreq(len(x), 1.0 / SR)
    spec *= 1.0 / (1.0 + (fc / np.maximum(f, 1.0)) ** 2)
    return np.fft.irfft(spec, len(x))


def _noise(dur, rng):
    return rng.standard_normal(max(1, int(round(dur * SR)))) * 0.35


def _drum(voice, dur, rng):
    n = max(1, int(round(dur * SR)))
    t = np.arange(n) / SR
    if voice == 'kick':
        f = 45.0 + 105.0 * np.exp(-t / 0.045)
        body = np.sin(2.0 * np.pi * np.cumsum(f) / SR) * np.exp(-t / 0.12)
        click = _fft_highpass(_noise(dur, rng), 1800.0) * np.exp(-t / 0.006) * 0.25
        return body + click
    if voice == 'snare':
        tone = np.sin(2.0 * np.pi * 185.0 * t) * np.exp(-t / 0.06) * 0.35
        ratt = _fft_highpass(_noise(dur, rng), 900.0) * np.exp(-t / 0.11)
        return tone + ratt
    if voice in ('hat', 'ohat'):
        decay = 0.09 if voice == 'ohat' else 0.035
        return _fft_highpass(_noise(dur, rng), 6000.0) * np.exp(-t / decay) * 0.55
    if voice == 'crash':
        sparkle = sum(np.sin(2.0 * np.pi * f * t) for f in (3111.0, 4157.0, 5230.0)) * 0.08
        return (_fft_highpass(_noise(dur, rng), 3500.0) * np.exp(-t / 0.4) * 0.6 + sparkle * np.exp(-t / 0.5))
    if voice == 'tom':
        f = 105.0 + 115.0 * np.exp(-t / 0.05)
        return np.sin(2.0 * np.pi * np.cumsum(f) / SR) * np.exp(-t / 0.16)
    if voice == 'metal':
        ping = np.sin(2.0 * np.pi * 1800.0 * t) * np.exp(-t / 0.03)
        return ping + _fft_highpass(_noise(dur, rng), 4000.0) * np.exp(-t / 0.02) * 0.3
    return np.zeros(n)


def _voice(voice, midi, dur, rng, glide_from=None):
    hz = _hz(midi)
    if voice in DRUM_VOICES:
        return _drum(voice, dur, rng)
    if voice == 'fm_bell':
        return _bell(hz, dur)
    if voice == 'psg_lead' and glide_from is not None:
        n = max(1, int(round(dur * SR)))
        t = np.arange(n) / SR
        rise = np.minimum(1.0, t / max(dur * 0.55, 1e-3))
        f = glide_from * (hz / glide_from) ** rise
        vib = 1.0 + 0.018 * np.sin(2.0 * np.pi * 5.5 * t)
        tone = np.sin(2.0 * np.pi * np.cumsum(f * vib) / SR)
        return tone * _env(n, 0.01, 0.05, 0.9, 0.08)
    percussive = voice in ('pulse_stab', 'pulse_pluck', 'pulse_pluck12')
    if voice in ('tri_bass', 'tri_lead'):
        sig = _tri(hz, dur)
    elif voice in ('sid_saw_bass', 'sid_detune', 'psg_buzz'):
        sig = _saw(hz, dur)
    elif voice == 'wav_pad':
        sig = _tri(hz, dur, 8) * 0.6 + np.sin(2.0 * np.pi * hz * 2.0 * np.arange(len(_tri(hz, dur, 8))) / SR) * 0.1
    else:
        duty = {'pulse_lead12': 0.125, 'pulse_pluck12': 0.125, 'pulse_stab': 0.25}.get(voice, 0.25)
        sig = _pulse(hz, dur, duty)
    n = len(sig)
    if percussive:
        return sig * np.exp(-np.arange(n) / SR / 0.06)
    return sig * _env(n, 0.006, 0.08, 0.72, min(0.06, n / SR * 0.4))


def _pan_gains(pan):
    ang = (pan + 1.0) * np.pi / 4.0
    return float(np.cos(ang)), float(np.sin(ang))


def render(score, path):
    if np is None:
        raise SystemExit('--render needs numpy (try Blender\'s bundled Python 3.11)')
    rng = np.random.default_rng(SEED)
    spb = 60.0 / score.bpm
    loop_samples = int(round(score.beats * spb * SR))
    total = loop_samples + int(round(TAIL_SECONDS * SR))
    left = np.zeros(total)
    right = np.zeros(total)

    for part in score.parts:
        prev = None
        for (b, midi, vel, d) in part.notes:
            start = int(round(b * spb * SR))
            if start >= total:
                continue
            tail = VOICE_TAIL.get(part.voice, 0.06)
            dur = max(d * spb, 0.02) + tail
            glide = prev if part.voice == 'psg_lead' else None
            prev = _hz(midi)
            sig = _voice(part.voice, midi, dur, rng, glide) * (vel / 127.0) * (10.0 ** (part.gain_db / 20.0))
            end = min(total, start + len(sig))
            if end <= start:
                continue
            gl, gr = _pan_gains(part.pan)
            left[start:end] += sig[:end - start] * gl
            right[start:end] += sig[:end - start] * gr

    # Fold the ring-out of the last bars back into the loop start.
    tail_n = total - loop_samples
    left[:tail_n] += left[loop_samples:]
    right[:tail_n] += right[loop_samples:]
    left = left[:loop_samples].copy()
    right = right[:loop_samples].copy()

    # Crossfade the seam so the last samples flow into the first.
    xf = min(int(round(SEAM_SECONDS * SR)), loop_samples // 4)
    ramp = np.linspace(0.0, 1.0, xf)
    for ch in (left, right):
        head = ch[:xf].copy()
        ch[:xf] = head * ramp + ch[-xf:] * (1.0 - ramp)

    left = np.tanh(left * SOFT_DRIVE) / np.tanh(SOFT_DRIVE)
    right = np.tanh(right * SOFT_DRIVE) / np.tanh(SOFT_DRIVE)

    rms = float(np.sqrt(np.mean((left * left + right * right) * 0.5)) + 1e-12)
    peak = float(max(np.abs(left).max(), np.abs(right).max(), 1e-12))
    gain = min(10.0 ** (LOUDNESS_RMS_DB / 20.0) / rms, PEAK_CEILING / peak)
    left *= gain
    right *= gain

    pcm = (np.clip(np.stack([left, right], axis=1), -1.0, 1.0) * 32767.0).astype('<i2')
    with tempfile.TemporaryDirectory() as tmp:
        wav_path = os.path.join(tmp, 'boss_toon_cel.wav')
        with wave.open(wav_path, 'wb') as w:
            w.setnchannels(2)
            w.setsampwidth(2)
            w.setframerate(SR)
            w.writeframes(pcm.tobytes())
        ffmpeg = os.environ.get('FFMPEG', 'ffmpeg')
        import subprocess
        subprocess.run([ffmpeg, '-y', '-loglevel', 'error', '-i', wav_path, '-ar', str(SR), '-ac', '2',
                        '-c:a', 'libvorbis', '-q:a', '5', '-fflags', '+bitexact', '-flags:a', '+bitexact',
                        '-map_metadata', '-1', path], check=True)
    print('%-24s %5.2f s  %6.1f KB  rms %5.1f dBFS  peak %5.1f dBFS' % (
        os.path.basename(path), loop_samples / SR, os.path.getsize(path) / 1024.0,
        20.0 * np.log10(rms * gain), 20.0 * np.log10(peak * gain)))


def main():
    ap = argparse.ArgumentParser(description=__doc__.split('\n')[0])
    ap.add_argument('--midi', help='folder to write boss_toon_cel.mid into')
    ap.add_argument('--render', help='write the OGG loop to this path')
    ap.add_argument('--list', action='store_true')
    a = ap.parse_args()
    s = boss_l4()
    if a.list or (not a.midi and not a.render):
        print('%-26s %-24s %3d bpm %3d bars %6.2f s  %s' % (s.id, s.title, s.bpm, s.bars, s.seconds(), s.kind))
    if a.midi:
        os.makedirs(a.midi, exist_ok=True)
        write_midi(s, os.path.join(a.midi, s.id + '.mid'))
        print('wrote %s' % os.path.join(a.midi, s.id + '.mid'))
    if a.render:
        os.makedirs(os.path.dirname(os.path.abspath(a.render)), exist_ok=True)
        render(s, a.render)


if __name__ == '__main__':
    main()
