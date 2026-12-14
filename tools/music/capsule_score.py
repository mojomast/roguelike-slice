"""Shotty Pew Pew 2 soundtrack: the score, as code.

Pure Python 3 (standard library only). Every cue is a function that returns a Score
(parts of notes in beats). `python3 tools/music/capsule_score.py --midi assets/music/midi`
writes an editable type-1 MIDI file per cue. The audio in assets/music/ was rendered from
these scores with the offline renderer's chip engines (2A03 pulse, SID triangle/pulse/saw/noise,
PSG49 square, plus a little wavetable and FM). See docs/MUSIC.md.

Voices are chip-style keys (pulse_lead, tri_bass, kick, ...). The MIDI export maps them to
General MIDI programs so the files open in any DAW or tracker.
"""
import argparse, os, struct

NAMES = {'C': 0, 'D': 2, 'E': 4, 'F': 5, 'G': 7, 'A': 9, 'B': 11}


def pitch(name):
    """'C#4' -> 61 (C4 = 60). Accepts # and b."""
    n = NAMES[name[0].upper()]; i = 1
    while i < len(name) and name[i] in '#b':
        n += 1 if name[i] == '#' else -1; i += 1
    return n + 12 * (int(name[i:]) + 1)


QUAL = {'': (0, 4, 7), 'm': (0, 3, 7), '5': (0, 7, 12), '7': (0, 4, 7, 10), 'm7': (0, 3, 7, 10), 'maj7': (0, 4, 7, 11),
        'sus2': (0, 2, 7), 'sus4': (0, 5, 7), 'dim': (0, 3, 6), 'aug': (0, 4, 8), 'add9': (0, 4, 7, 14), 'm9': (0, 3, 7, 10, 14),
        '9': (0, 4, 7, 10, 14), '13': (0, 4, 10, 14, 21), 'maj9': (0, 4, 7, 11, 14), 'm7b5': (0, 3, 6, 10), '7b9': (0, 4, 7, 10, 13),
        'maj7#11': (0, 4, 7, 11, 18), '6': (0, 4, 7, 9)}


def chord(sym, octave=3):
    """'F#m7' -> MIDI pitches with the root in `octave`."""
    root = sym[0]; i = 1
    while i < len(sym) and sym[i] in '#b':
        root += sym[i]; i += 1
    r = pitch(root + str(octave))
    return [r + x for x in QUAL[sym[i:]]]


SCALES = {'major': (0, 2, 4, 5, 7, 9, 11), 'minor': (0, 2, 3, 5, 7, 8, 10), 'dorian': (0, 2, 3, 5, 7, 9, 10),
          'phrygian': (0, 1, 3, 5, 7, 8, 10), 'lydian': (0, 2, 4, 6, 7, 9, 11), 'harmonic': (0, 2, 3, 5, 7, 8, 11)}


class Part:
    def __init__(self, name, voice, pan=0.0, gain_db=0.0):
        self.name, self.voice, self.pan, self.gain_db, self.notes = name, voice, pan, gain_db, []

    def n(self, beat, p, vel=100, dur=0.5):
        self.notes.append((round(float(beat), 4), int(p), max(1, min(127, int(vel))), max(0.02, float(dur))))
        return self


class Score:
    def __init__(self, cue_id, title, bpm, bars, kind='loop', key='A', scale='minor', style='', bpb=4, event=''):
        self.id, self.title, self.bpm, self.bars, self.kind, self.bpb = cue_id, title, bpm, bars, kind, bpb
        self.key, self.scale, self.style, self.event, self.parts = key, scale, style, event, []

    def part(self, name, voice, pan=0.0, gain_db=0.0):
        p = Part(name, voice, pan, gain_db); self.parts.append(p); return p

    @property
    def beats(self): return self.bars * self.bpb

    def seconds(self): return self.beats * 60.0 / self.bpm

    def scale_pcs(self):
        return [(pitch(self.key + '4') + x) % 12 for x in SCALES[self.scale]]


# ---------------------------------------------------------------- writing helpers
def mel(part, start, text, vel=100, gate=0.9, octave=0, accent_every=None):
    """Melody text: 'A4:.5 C5:.5 r:1 E5:2>' (note:beats, r = rest, > = accent, | bar lines ignored). Returns end beat."""
    b = float(start)
    for tok in text.replace('|', ' ').split():
        acc = tok.endswith('>'); tok = tok.rstrip('>')
        name, _, d = tok.partition(':'); d = float(d)
        if name != 'r':
            part.n(b, pitch(name) + 12 * octave, min(127, vel + (14 if acc else 0)), d * gate)
        b += d
    return b


def harmonize(src, dst, score, steps=-2, vel_scale=0.8, start=None, end=None):
    """Copy src's notes into dst moved `steps` scale degrees (diatonic, e.g. -2 = a third below)."""
    pcs = score.scale_pcs()
    for (b, p, v, d) in list(src.notes):
        if (start is not None and b < start) or (end is not None and b >= end):
            continue
        # walk diatonic steps from the nearest scale tone
        q = p
        while q % 12 not in pcs:
            q -= 1
        k = abs(steps); s = 1 if steps > 0 else -1
        while k:
            q += s
            while q % 12 not in pcs:
                q += s
            k -= 1
        dst.n(b, q, v * vel_scale, d)


def arp(part, start, chords, pattern, step=0.25, beats_per_chord=4, octave=4, vel=90, gate=0.8, accent=None):
    """Arpeggiate each chord: pattern indexes chord tones (wrapping up an octave per lap)."""
    b = float(start)
    for sym in chords:
        tones = chord(sym, octave); n = int(round(beats_per_chord / step))
        for i in range(n):
            k = pattern[i % len(pattern)]
            if k is None:
                continue
            p = tones[k % len(tones)] + 12 * (k // len(tones))
            v = vel + (12 if accent and i % accent == 0 else 0)
            part.n(b + i * step, p, v, step * gate)
        b += beats_per_chord
    return b


def bassline(part, start, chords, rhythm, beats_per_chord=4, octave=2, vel=100, gate=0.85):
    """rhythm: one char per 16th for one chord: R root, O octave up, 5 fifth, 3 third, 7 flat seventh, - hold, . rest."""
    b = float(start); step = beats_per_chord / len(rhythm)
    for sym in chords:
        tones = chord(sym, octave); root = tones[0]
        third = tones[1] if len(tones) > 1 else root + 4
        for i, c in enumerate(rhythm):
            if c in '.-':
                continue
            j = i + 1
            while j < len(rhythm) and rhythm[j] == '-':
                j += 1
            p = {'R': root, 'O': root + 12, '5': root + 7, '3': third, '7': root + 10, 'L': root - 12}[c]
            part.n(b + i * step, p, vel - (0 if i % 4 == 0 else 8), (j - i) * step * gate)
        b += beats_per_chord
    return b


def drums(part, start, bars, pat, step=0.25, note=60, vel=100, bpb=4, dur=None):
    """pat: one char per step for one bar: X accent, x hit, g ghost, . rest."""
    for bar in range(bars):
        for i, c in enumerate(pat):
            if c == '.':
                continue
            v = {'X': vel + 18, 'x': vel, 'g': vel * 0.55}[c]
            part.n(start + bar * bpb + i * step, note, v, dur or max(step, 0.5))
    return start + bars * bpb


def pad(part, start, chords, beats_per_chord=4, octave=4, vel=70, gate=0.98):
    b = float(start)
    for sym in chords:
        for p in chord(sym, octave):
            part.n(b, p, vel, beats_per_chord * gate)
        b += beats_per_chord
    return b


def swing(part, amount=0.62, grid=0.5):
    """push off-beat 8ths late (0.5 = straight, 0.667 = triplet shuffle)."""
    out = []
    for (b, p, v, d) in part.notes:
        pos = b / grid; i = int(round(pos))
        if abs(pos - i) < 1e-4 and i % 2 == 1:
            b = (i - 1) * grid + 2 * grid * amount
        out.append((round(b, 4), p, v, d))
    part.notes = out


def fill(part, start, beats=1.0, note=60, vel=96, step=0.25, rise=True):
    n = int(beats / step)
    for i in range(n):
        part.n(start + i * step, note + (i * 2 if rise else 0), vel + i * 2, step)


# ---------------------------------------------------------------- cues
TITLE_THEME = ("A4:.5 C5:.5 E5:.5 A5:1.5 G5:.5 E5:.5 | F5:1.5 E5:.5 C5:1 A4:1 | G4:.5 C5:.5 E5:.5 G5:1.5 F5:.5 E5:.5 | D5:2 B4:1 G4:1 |"
               "A4:.5 C5:.5 E5:.5 A5:1.5 B5:.5 C6:.5 | C6:1.5 A5:.5 F5:1 A5:1 | B5:1.5 G5:.5 D5:1 B4:1 | B4:1 E5:1 G#5:2")
TITLE_CH = ['Am', 'F', 'C', 'G', 'Am', 'F', 'G', 'E']


def title():
    S = Score('title', 'Shotty Pew Pew 2 (Title)', 132, 32, key='A', scale='minor', style='all', event='title')
    lead = S.part('Lead', 'pulse_lead', 0.05); harm = S.part('Harmony', 'pulse_harm', -0.25, -2)
    ar = S.part('Arp', 'sid_arp', 0.3, -3); bass = S.part('Bass', 'sid_saw_bass'); padp = S.part('Pad', 'wav_pad', 0.0, -4)
    k = S.part('Kick', 'kick'); sn = S.part('Snare', 'snare'); hh = S.part('Hat', 'hat', 0.2); cr = S.part('Crash', 'crash', -0.2); tm = S.part('Tom', 'tom')
    intro = ['Am', 'Am', 'F', 'G']; B = ['Dm', 'Am', 'Bb', 'F', 'Dm', 'Am', 'E', 'E']; outro = ['F', 'G', 'E', 'E']
    allch = intro + TITLE_CH + TITLE_CH + B + outro
    arp(ar, 0, allch, [0, 1, 2, 3, 2, 1, 3, 2], step=0.25, octave=4, vel=78, accent=4)
    bassline(bass, 0, allch, 'R.O.R.O.R.O.R.OR')
    drums(k, 0, 4, 'x.......x.......'); drums(hh, 0, 4, '..x...x...x...x.')
    drums(k, 16, 28, 'x...x...x...x...'); drums(sn, 16, 28, '....x.......x...'); drums(hh, 16, 28, '..x...x...x...xg')
    for b in (16, 48, 80, 112): cr.n(b, 64, 110, 2)
    for b in (15, 47, 79, 111, 127): fill(tm, b, 1, 52, 90)
    mel(lead, 16, TITLE_THEME, 104)
    mel(lead, 48, TITLE_THEME, 104, octave=0)
    harmonize(lead, harm, S, -2, 0.8, start=48, end=80)
    mel(lead, 80, "F5:1.5 E5:.5 D5:1 A4:1 | C5:1.5 B4:.5 A4:1 E5:1 | D5:1.5 C5:.5 Bb4:1 D5:1 | C5:3 r:1 |"
                  "F5:1 A5:1 D6:1.5 C6:.5 | C6:1 B5:.5 A5:.5 E5:2 | G#5:1 B5:1 E6:2 | D6:.5 C6:.5 B5:.5 G#5:.5 E5:2", 100)
    pad(padp, 80, B, octave=4, vel=64)
    mel(lead, 112, "A5:1.5 C6:.5 F6:2 | G5:1.5 B5:.5 D6:2 | E6:1 D6:1 B5:1 G#5:1 | E5:2 r:2", 96)
    return S


def stage_neon():
    S = Score('stage_neon_synthwave', 'Neon Reef', 140, 64, key='F#', scale='minor', style='neon_synthwave', event='stage')
    lead = S.part('Lead', 'sid_pwm_lead', 0.0); harm = S.part('Harmony', 'pulse_harm', -0.3, -3); ech = S.part('Echo', 'pulse_pluck12', 0.35, -6)
    ar = S.part('Arp', 'sid_arp', 0.25, -2); ar2 = S.part('Arp2', 'pulse_pluck', -0.25, -6)
    bass = S.part('Bass', 'sid_saw_bass'); sub = S.part('Sub', 'tri_bass', 0, -4); padp = S.part('Pad', 'wav_pad', 0, -3)
    k = S.part('Kick', 'kick'); sn = S.part('Snare', 'snare'); hh = S.part('Hat', 'hat', 0.2); oh = S.part('OpenHat', 'ohat', -0.15)
    cr = S.part('Crash', 'crash', -0.2); tm = S.part('Tom', 'tom')
    A = ['F#m', 'D', 'A', 'E'] * 2; Bc = ['Bm', 'D', 'F#m', 'C#', 'Bm', 'D', 'E', 'E']
    secs = [('intro', A), ('A', A + A), ('B', Bc + Bc), ('break', A), ('A2', A + A)]
    allch = sum([c for _, c in secs], [])
    arp(ar, 0, allch, [0, 1, 2, 4, 2, 1, 4, 2, 0, 1, 2, 4, 5, 4, 2, 1], step=0.25, octave=4, vel=80, accent=4)
    bassline(bass, 0, allch[:8], 'R.R.R.R.R.R.R.R.')
    bassline(bass, 32, allch[8:40], 'RROR RROR RROR R5O5'.replace(' ', '')[:16])
    bassline(bass, 160, allch[40:48], 'R-------R-------')
    bassline(bass, 192, allch[48:], 'RROR RROR RROR R5O5'.replace(' ', '')[:16])
    bassline(sub, 0, allch, 'R---------------', octave=1, vel=90)
    pad(padp, 0, A, octave=4, vel=60); pad(padp, 160, A, octave=4, vel=66); pad(padp, 96, Bc + Bc, octave=4, vel=52)
    arp(ar2, 96, Bc + Bc, [0, None, 2, None, 1, None, 2, 3], step=0.5, octave=5, vel=70)
    # drums
    drums(k, 0, 8, 'x.......x.......'); drums(hh, 16, 4, 'x.x.x.x.x.x.x.x.')
    for start, bars in ((32, 32), (192, 16)):
        drums(k, start, bars, 'x...x...x...x...'); drums(sn, start, bars, '....X.......X...')
        drums(hh, start, bars, 'xgx.xgx.xgx.xgxg'); drums(oh, start, bars, '..x...x...x...x.', dur=0.5)
    drums(k, 160, 8, 'x.........x.....'); drums(sn, 176, 4, '........X.......')
    for b in (32, 96, 192, 224): cr.n(b, 64, 112, 3)
    for b in (31, 95, 159, 191, 223, 255): fill(tm, b, 1, 50, 92)
    for b in range(188, 192): sn.n(b, 50, 80 + (b - 188) * 10, 0.25); sn.n(b + 0.5, 50, 80 + (b - 188) * 10, 0.25)
    T = ("F#5:.75 A5:.75 C#6:.5 B5:1 A5:1 | F#5:.75 A5:.75 D6:.5 C#6:1 A5:1 | E5:.75 A5:.75 C#6:.5 E6:1 C#6:.5 B5:.5 | B5:1.5 G#5:.5 E5:2 |"
         "F#5:.75 A5:.75 C#6:.5 B5:1 A5:1 | A5:.75 F#5:.75 D6:.5 E6:1 F#6:1 | E6:.75 C#6:.75 A5:.5 C#6:1 E6:1 | E6:1.5 C#6:.5 B5:1 G#5:1")
    mel(lead, 32, T, 100); mel(lead, 64, T, 104)
    harmonize(lead, harm, S, -2, 0.75, start=64, end=96)
    Bm = ("D6:1.5 C#6:.5 B5:1 F#5:1 | A5:1.5 B5:.5 A5:1 F#5:1 | C#6:1.5 B5:.5 A5:1 F#5:1 | G#5:1 F5:1 C#5:2 |"
          "D5:.5 F#5:.5 B5:.5 D6:1.5 C#6:.5 B5:.5 | A5:.5 D6:.5 F#6:1.5 E6:.5 D6:1 | E6:2 B5:1 G#5:1 | E5:1 G#5:1 B5:1 D6:1")
    mel(lead, 96, Bm, 98); mel(lead, 128, Bm, 104)
    harmonize(lead, harm, S, 2, 0.7, start=128, end=160)
    mel(ech, 160, "C#6:2 A5:2 | D6:2 F#5:2 | E6:2 C#6:2 | B5:4 | C#6:2 A5:2 | D6:2 F#6:2 | E6:2 C#6:2 | G#5:4", 72)
    mel(lead, 192, T, 106); mel(lead, 224, T, 108, octave=0)
    harmonize(lead, harm, S, -2, 0.75, start=192, end=256)
    for (b, p, v, d) in [x for x in lead.notes if x[0] >= 192]:
        ech.n(b + 0.75, p, v * 0.55, d)
    return S


def stage_hard_surface():
    S = Score('stage_hardsurface_pixel', 'Iron Lattice', 150, 64, key='D', scale='minor', style='hardsurface_pixel', event='stage')
    lead = S.part('Lead', 'pulse_lead25', 0.1); harm = S.part('Harmony', 'pulse_harm', -0.3, -2)
    tri = S.part('Bass', 'tri_bass'); ar = S.part('Arp', 'pulse_pluck12', -0.2, -4)
    k = S.part('Kick', 'kick'); sn = S.part('Snare', 'snare'); hh = S.part('Hat', 'hat', 0.2); cr = S.part('Crash', 'crash'); tm = S.part('Tom', 'tom')
    A = ['Dm', 'Gm', 'F', 'A', 'Dm', 'Gm', 'A', 'Dm']; Bc = ['Bb', 'C', 'F', 'Dm', 'Gm', 'C', 'A', 'A']; Cc = ['Dm', 'Bb', 'C', 'A'] * 2
    intro = ['Dm', 'Dm', 'Bb', 'A']
    plan = intro + A + A + Bc + Bc + Cc + A + A + ['Dm', 'Bb', 'A', 'A']
    bassline(tri, 0, plan, 'R.R.5.R.R.R.5.O.', vel=110)
    drums(sn, 0, 3, 'x.gx.gx.x.gxxgxg', vel=90); fill(sn, 12, 4, 50, 80, step=0.25, rise=False)
    for s0, n in ((16, 32), (176, 20)):
        drums(k, s0, n, 'x.....x.x.......'); drums(sn, s0, n, '....x.......x.gx'); drums(hh, s0, n, 'x.x.x.x.x.x.x.x.')
    drums(k, 144, 8, 'x.......x.......'); drums(sn, 144, 8, '........x.......'); drums(hh, 144, 8, 'x.xxx.xxx.xxx.xx', vel=80)
    for b in (16, 80, 144, 176, 208, 240): cr.n(b, 64, 112, 3)
    for b in (79, 143, 175, 207, 239, 255): fill(tm, b, 1, 52, 92)
    TA = ("D5:.75 D5:.25 F5:.5 A5:.5 D6:1 C6:.5 A5:.5 | Bb5:.75 A5:.25 G5:.5 F5:.5 G5:1 E5:1 | F5:.75 F5:.25 A5:.5 C6:.5 F6:1 E6:.5 C6:.5 | E6:1.5 D6:.25 C#6:.25 A5:2 |"
          "D5:.75 D5:.25 F5:.5 A5:.5 D6:1 E6:.5 F6:.5 | G6:1 F6:.5 E6:.5 D6:1 Bb5:1 | A5:.75 G5:.25 F5:.5 E5:.5 F5:.5 G5:.5 A5:.5 C#6:.5 | D6:2 A5:1 r:1")
    TB = ("F5:1 Bb5:1 D6:1.5 C6:.5 | C6:1 G5:1 E5:1 C5:1 | F5:.75 G5:.25 A5:.5 C6:.5 F6:2 | D6:1.5 C6:.5 A5:2 |"
          "Bb5:.75 A5:.25 G5:.5 Bb5:.5 D6:1 G6:1 | E6:.75 D6:.25 C6:.5 Bb5:.5 C6:1 E6:1 | C#6:.5 E6:.5 A6:2 G6:.5 E6:.5 | C#6:2 A5:2")
    mel(lead, 16, TA, 104); mel(lead, 48, TA, 108); harmonize(lead, harm, S, -2, 0.8, start=48, end=80)
    mel(lead, 80, TB, 104); mel(lead, 112, TB, 108); harmonize(lead, harm, S, -2, 0.8, start=112, end=144)
    arp(ar, 144, Cc, [0, 1, 2, 3, 2, 1] * 2 + [0, 1, 2, 1], step=0.25, octave=5, vel=88)
    mel(lead, 144, "A5:4 | Bb5:4 | C6:4 | C#6:4 | D6:2 F6:2 | F6:2 D6:2 | E6:2 G6:2 | A6:4", 92, gate=0.98)
    mel(lead, 176, TA, 108, octave=0); mel(lead, 208, TA, 110); harmonize(lead, harm, S, -2, 0.8, start=176, end=240)
    mel(lead, 240, "D6:.75 D6:.25 A5:.5 F5:.5 D5:2 | Bb5:.75 Bb5:.25 F5:.5 D5:.5 Bb4:2 | A4:.5 C#5:.5 E5:.5 A5:.5 C#6:.5 E6:.5 A6:1 | r:4", 104)
    return S


def stage_low_poly():
    S = Score('stage_lowpoly_flat', 'Facet Drift', 104, 48, key='F', scale='lydian', style='lowpoly_flat', event='stage')
    lead = S.part('Lead', 'tri_lead', 0.0); bell = S.part('Bells', 'fm_bell', 0.3, -2); ar = S.part('Arp', 'pulse_pluck12', -0.3, -5)
    airp = S.part('Air', 'wav_air', 0, -2); bass = S.part('Bass', 'tri_bass', 0, -3)
    k = S.part('Kick', 'kick', 0, -5); hh = S.part('Hat', 'hat', 0.25, -3); mt = S.part('Tick', 'metal', -0.25, -8)
    C = ['Fmaj7', 'G', 'Em7', 'Am7', 'Dm9', 'Cmaj7', 'Bbmaj7', 'Csus4']
    plan = C + C + C + C + C + C
    pad(airp, 0, plan, octave=4, vel=60)
    bassline(bass, 0, plan, 'R-------5---O---', vel=92)
    arp(ar, 32, plan[8:], [0, 2, 4, 1, 3, 5, 2, 4], step=0.5, octave=5, vel=70)
    arp(bell, 0, C, [4, None, None, 2, None, None, 5, None], step=0.5, octave=5, vel=80)
    drums(k, 64, 24, 'x.........x.....'); drums(hh, 64, 24, '..x...x...x...x.'); drums(mt, 96, 16, '....x.......x..g')
    M = ("A5:2 B5:1 C6:1 | D6:3 B5:1 | G5:2 E5:1 G5:1 | C6:3 r:1 | F5:1 A5:1 E6:2 | D6:1 C6:1 B5:1 G5:1 | A5:2 F5:1 D5:1 | G5:3 r:1")
    mel(lead, 32, M, 100, gate=0.95); mel(lead, 64, M, 104, gate=0.95)
    mel(bell, 96, M, 84, octave=1, gate=0.6); mel(lead, 96, "F5:4 | G5:4 | E5:4 | A5:4 | D5:4 | E5:4 | F5:4 | G5:4", 84)
    mel(bell, 128, "C6:2 A5:2 | B5:2 D6:2 | G5:2 B5:2 | E6:4 | F6:2 E6:2 | D6:2 C6:2 | A5:2 F5:2 | G5:4", 78, gate=0.7)
    mel(lead, 160, M, 92, gate=0.95)
    return S


def stage_toon():
    S = Score('stage_toon_cel', 'Ink & Bounce', 156, 64, key='C', scale='major', style='toon_cel', event='stage')
    lead = S.part('Lead', 'pulse_lead12', 0.1); harm = S.part('Harmony', 'pulse_harm', -0.25, -3); stab = S.part('Stabs', 'pulse_stab', -0.3, -5)
    bell = S.part('Xylo', 'fm_bell', 0.35, -3); bass = S.part('Bass', 'tri_bass')
    k = S.part('Kick', 'kick'); sn = S.part('Snare', 'snare'); hh = S.part('Hat', 'hat', 0.2); tm = S.part('Tom', 'tom'); cr = S.part('Crash', 'crash')
    A = ['C', 'Am', 'F', 'G7', 'C', 'E7', 'F', 'G7']; B = ['F', 'Fm', 'C', 'A7', 'Dm', 'G7', 'C', 'C']; I = ['C', 'G7', 'C', 'G7']
    plan = I + A + A + B + B + A + A + ['F', 'G7', 'C', 'C', 'F', 'G7', 'C', 'C'] + ['C', 'G7', 'C', 'C']
    bassline(bass, 0, plan, 'R...5...R...5.3.', vel=108, gate=0.6)
    for i, sym in enumerate(plan):
        for off in (1, 3):
            for p in chord(sym, 4)[:3]:
                stab.n(i * 4 + off, p, 76, 0.4)
    drums(k, 0, 64, 'x.......x.......'); drums(sn, 16, 40, '....x.......x..g'); drums(hh, 0, 64, 'x.x.x.x.x.x.x.x.')
    drums(tm, 224, 8, '....x.x.....xxx.', note=50)
    for b in (16, 80, 144, 224, 252): cr.n(b, 64, 108, 2)
    for b in (15, 79, 143, 223): fill(tm, b, 1, 55, 92)
    TA = ("E5:.5 G5:.5 C6:1 B5:.5 A5:.5 G5:1 | A5:.5 C6:.5 E6:1 D6:.5 C6:.5 A5:1 | F5:.5 A5:.5 C6:.5 A5:.5 F5:.5 G5:.5 A5:1 | G5:1.5 F5:.5 D5:1 B4:1 |"
          "E5:.5 G5:.5 C6:1 B5:.5 A5:.5 G5:1 | G#5:.5 B5:.5 E6:1 D6:.5 B5:.5 G#5:1 | A5:.5 C6:.5 F6:1 E6:.5 D6:.5 C6:.5 A5:.5 | G5:1 B5:1 D6:1 r:1")
    TB = ("A5:1 C6:.5 A5:.5 F5:2 | Ab5:1 C6:.5 Ab5:.5 F5:2 | G5:.5 E5:.5 C5:.5 E5:.5 G5:1 C6:1 | C#6:1 A5:1 E5:.5 G5:.5 C#6:1 |"
          "D6:1.5 A5:.5 F5:1 D5:1 | F5:.5 G5:.5 B5:.5 D6:.5 F6:1 D6:1 | E6:2 G5:.5 A5:.5 B5:.5 C6:.5 | C6:3 r:1")
    mel(lead, 16, TA, 100, gate=0.7); mel(lead, 48, TA, 104, gate=0.7); harmonize(lead, harm, S, -2, 0.75, start=48, end=80)
    mel(lead, 80, TB, 100, gate=0.75); mel(bell, 112, TB, 86, gate=0.5); mel(lead, 112, TB, 100, gate=0.75, octave=-1)
    mel(lead, 144, TA, 104, gate=0.7); mel(lead, 176, TA, 106, gate=0.7); harmonize(lead, harm, S, 2, 0.7, start=176, end=208)
    arp(bell, 208, ['F', 'G7', 'C', 'C', 'F', 'G7', 'C', 'C'], [0, 1, 2, 3, 2, 1, 0, 1], step=0.5, octave=5, vel=84)
    mel(lead, 240, "C6:.5 G5:.5 E5:.5 G5:.5 | B5:.5 G5:.5 D5:.5 F5:.5 | E5:.5 G5:.5 C6:1 | r:2 C5:.5 r:1.5", 104)
    for p in (lead, harm, stab, bell, bass, hh, sn):
        swing(p, 0.62)
    return S


def stage_biomech():
    S = Score('stage_biomech', 'Marrow Engine', 96, 40, key='C#', scale='phrygian', style='biomech', event='stage')
    buzz = S.part('Buzz', 'psg_buzz', 0.0, -1); lead = S.part('Lead', 'sid_detune', 0.15); lead2 = S.part('Ghost', 'sid_detune', -0.25, -6)
    dr = S.part('Drone', 'pulse_pad', 0, -4); sub = S.part('Sub', 'tri_bass', 0, -2)
    k = S.part('Kick', 'kick', 0, 1); sn = S.part('Snare', 'snare'); mt = S.part('Metal', 'metal', 0.3); tm = S.part('Tom', 'tom', -0.2)
    hh = S.part('Hat', 'hat', 0.2, -2); cr = S.part('Crash', 'crash')
    roots = ['C#', 'C#', 'D', 'C#', 'A', 'A', 'G#', 'C#']
    plan = (roots * 5)[:40]
    for i, r in enumerate(plan):
        b = i * 4; R = pitch(r + '2')
        if i >= 4:
            for j, off in enumerate([0, 0, 12, 0, 1, 0, 12, 0, 0, 7, 0, 12, 1, 0, 13, 0]):
                buzz.n(b + j * 0.25, R + off, 100 if j % 4 == 0 else 80, 0.2)
        sub.n(b, R - 12, 96, 3.9)
        dr.n(b, R + 12, 64, 3.9); dr.n(b, R + 19, 58, 3.9)
    drums(mt, 0, 4, 'x.........x.....', vel=80)
    drums(k, 16, 24, 'x..x..x...x..x..'); drums(sn, 16, 24, '....x.......x...'); drums(hh, 16, 24, 'xgxgxgxgxgxgxgxg', vel=70)
    drums(mt, 16, 24, '..x.....x.x...x.', vel=86)
    drums(k, 112, 8, 'x.......x..x....'); drums(tm, 112, 8, '....x..x..x.x.xx', note=48)
    for b in (16, 64, 112, 144): cr.n(b, 64, 110, 3)
    L = ("C#5:2 D5:1 E5:1 | D5:3 C#5:1 | G#4:2 A4:1 B4:1 | A4:2 G#4:2 | C#6:2 D6:1 E6:1 | F#6:2 E6:1 D6:1 | E6:1.5 D6:.5 C#6:2 | D6:2 C#6:2")
    mel(lead, 64, L, 100, gate=0.97); mel(lead, 96, L[:L.index('C#6:2 D6')], 102, gate=0.97)
    for (b, p, v, d) in list(lead.notes):
        lead2.n(b + 0.5, p + 12, v * 0.7, d)
    mel(lead, 128, "C#5:4 | D5:4 | E5:2 D5:2 | C#5:4 | G#4:4 | A4:4 | G#4:2 A4:2 | C#5:4", 96, gate=0.99)
    return S


def boss():
    S = Score('boss', 'Core Warden', 168, 48, key='E', scale='harmonic', style='all', event='boss')
    lead = S.part('Lead', 'pulse_lead', 0.05); harm = S.part('Harmony', 'pulse_harm', -0.3, -2); ar = S.part('Arp', 'sid_arp', 0.3, -3)
    bass = S.part('Bass', 'sid_saw_bass'); sub = S.part('Sub', 'tri_bass', 0, -3)
    k = S.part('Kick', 'kick'); sn = S.part('Snare', 'snare'); hh = S.part('Hat', 'hat', 0.2); cr = S.part('Crash', 'crash'); tm = S.part('Tom', 'tom')
    A = ['Em', 'C', 'D', 'B', 'Em', 'C', 'D', 'B']; B = ['Am', 'Em', 'F', 'B', 'Am', 'Em', 'F', 'B']
    plan = A + A + B + B + A + A
    bassline(bass, 0, plan, 'RRRRRRRRRRRROORR', gate=0.7); bassline(sub, 0, plan, 'R-------R-------', octave=1, vel=90)
    arp(ar, 0, plan, [0, 1, 2, 3, 0, 1, 2, 3, 4, 3, 2, 1, 0, 1, 2, 1], step=0.25, octave=4, vel=76)
    drums(k, 0, 48, 'x.x...x.x.x...x.'); drums(sn, 0, 48, '....x.......x...'); drums(hh, 0, 48, 'xxxxxxxxxxxxxxxx', vel=74)
    for b in (0, 64, 128, 160): cr.n(b, 64, 112, 3)
    for b in (63, 127, 191): fill(tm, b, 1, 52, 96)
    TA = ("E5:1 G5:.5 F#5:.5 E5:1 B4:1 | C5:1 E5:.5 D5:.5 C5:1 G4:1 | D5:1 F#5:.5 E5:.5 D5:1 A4:1 | B4:1.5 D#5:.5 F#5:1 B5:1 |"
          "E6:1 D6:.5 B5:.5 G5:1 E5:1 | C6:1 B5:.5 G5:.5 E5:1 C5:1 | D6:.5 C6:.5 B5:.5 A5:.5 F#5:1 D6:1 | D#6:2 B5:1 F#5:1")
    TB = ("A5:1.5 C6:.5 E6:1 A5:1 | G5:1.5 B5:.5 E6:1 G5:1 | F5:1.5 A5:.5 C6:1 F6:1 | F#6:1 D#6:1 B5:2 |"
          "A5:.5 B5:.5 C6:.5 E6:.5 A6:2 | G6:.5 F#6:.5 E6:.5 B5:.5 G5:2 | F6:.5 E6:.5 D6:.5 C6:.5 A5:1 C6:1 | B5:2 D#6:1 F#6:1")
    mel(lead, 0, TA, 104); mel(lead, 32, TA, 108); mel(lead, 64, TB, 104); mel(lead, 96, TB, 108)
    mel(lead, 128, TA, 110); mel(lead, 160, TA, 112)
    harmonize(lead, harm, S, -2, 0.8, start=32, end=64); harmonize(lead, harm, S, -2, 0.8, start=96, end=192)
    return S


def card_draft():
    S = Score('card_draft', 'Deal Me In', 100, 24, key='D', scale='dorian', style='all', event='draft')
    keys = S.part('Keys', 'fm_bell', 0.2, -2); lead = S.part('Lead', 'pulse_lead12', -0.1, -3); bass = S.part('Bass', 'tri_bass')
    padp = S.part('Pad', 'pulse_pad', 0, -6)
    k = S.part('Kick', 'kick', 0, -6); hh = S.part('Hat', 'hat', 0.25, -2); mt = S.part('Rim', 'metal', -0.2, -10)
    C = ['Dm9', 'G13', 'Cmaj7', 'A7b9'] * 2
    plan = C * 3
    for i, sym in enumerate(plan):
        tones = chord(sym, 4)[1:]
        for off in (0, 1.5, 2.5):
            for p in tones:
                keys.n(i * 4 + off, p, 70 if off else 78, 0.9 if off else 1.4)
    pad(padp, 0, plan, octave=4, vel=46)
    walk = {'Dm9': [50, 53, 57, 55], 'G13': [43, 47, 50, 49], 'Cmaj7': [48, 52, 55, 56], 'A7b9': [45, 49, 52, 51]}
    for i, sym in enumerate(plan):
        for j, p in enumerate(walk[sym]):
            bass.n(i * 4 + j, p, 96, 0.85)
    drums(k, 0, 24, 'x.........x.....', vel=80); drums(hh, 0, 24, '..x...xx..x...xx', vel=70); drums(mt, 32, 16, '....x.......x...', vel=80)
    M = ("A5:1.5 F5:.5 E5:.5 D5:.5 C5:1 | B4:1 D5:.5 F5:.5 E5:2 | E5:1.5 G5:.5 B5:1 A5:.5 G5:.5 | C#5:.5 E5:.5 G5:.5 Bb5:.5 A5:2 |"
         "D6:1 C6:.5 A5:.5 F5:1 E5:1 | F5:.5 E5:.5 D5:.5 B4:.5 C5:2 | E5:.5 G5:.5 B5:.5 D6:.5 C6:1 B5:1 | A5:3 r:1")
    mel(lead, 32, M, 92, gate=0.85); mel(lead, 64, M, 96, gate=0.85, octave=0)
    for p in (keys, lead, hh, bass):
        swing(p, 0.64)
    return S


def game_over_sting():
    S = Score('game_over_sting', 'Game Over (Sting)', 96, 3, kind='sting', key='A', scale='minor', style='all', event='game_over')
    lead = S.part('Lead', 'pulse_lead', 0.05); harm = S.part('Harmony', 'pulse_harm', -0.3, -1); bass = S.part('Bass', 'tri_bass'); cr = S.part('Crash', 'crash')
    mel(lead, 0, "A5:.5 G#5:.5 G5:.5 F#5:.5 F5:1 E5:1 | E5:1 D#5:.5 D5:.5 C5:1 B4:1 | A4:4", 104, gate=0.95)
    mel(harm, 0, "E5:.5 D#5:.5 D5:.5 C#5:.5 C5:1 C5:1 | B4:1 A4:.5 G#4:.5 A4:1 G#4:1 | E4:4", 84, gate=0.95)
    mel(bass, 0, "A2:2 F2:2 | E2:2 E2:2 | A1:4", 104, gate=0.98)
    cr.n(8, 64, 100, 3)
    return S


def game_over_loop():
    S = Score('game_over_loop', 'Game Over', 76, 16, key='A', scale='minor', style='all', event='game_over')
    lead = S.part('Lead', 'tri_lead', 0.0); padp = S.part('Pad', 'pulse_pad', 0, -2); bass = S.part('Bass', 'tri_bass', 0, -3)
    bell = S.part('Bell', 'fm_bell', 0.3, -6)
    C = ['Am', 'F', 'Dm', 'E', 'Am', 'F', 'G', 'E']
    pad(padp, 0, C + C, octave=4, vel=58); bassline(bass, 0, C + C, 'R-------5-------', vel=88)
    arp(bell, 0, C + C, [0, None, 1, None, 2, None, 1, None], step=0.5, octave=5, vel=60)
    mel(lead, 0, "A4:.5 C5:.5 E5:.5 A5:2.5 | F5:1.5 E5:.5 C5:1 A4:1 | F4:.5 A4:.5 D5:.5 F5:2.5 | E5:2 B4:1 G#4:1 |"
                 "A4:.5 C5:.5 E5:.5 A5:2.5 | C6:1.5 A5:.5 F5:1 A5:1 | B5:1.5 G5:.5 D5:1 B4:1 | G#4:4", 92, gate=0.95)
    mel(lead, 32, "E5:4 | C5:4 | D5:2 F5:2 | E5:4 | C5:2 E5:2 | F5:4 | D5:2 B4:2 | E5:4", 80, gate=0.97)
    return S


def stage_clear():
    S = Score('stage_clear', 'Sector Clear', 150, 4, kind='sting', key='C', scale='major', style='all', event='stage_clear')
    lead = S.part('Lead', 'pulse_lead', 0.05); harm = S.part('Harmony', 'pulse_harm', -0.3, -1); bass = S.part('Bass', 'tri_bass')
    k = S.part('Kick', 'kick'); sn = S.part('Snare', 'snare'); cr = S.part('Crash', 'crash')
    mel(lead, 0, "G4:.333 C5:.333 E5:.334 G5:1.5 E5:.5 G5:1 | Ab4:.333 C5:.333 Eb5:.334 Ab5:1.5 G5:.5 F5:1 | Bb4:.333 D5:.333 F5:.334 Bb5:1.5 A5:.5 Bb5:1 | C6:3 r:1", 108)
    harmonize(lead, harm, S, -2, 0.8)
    for i, r in enumerate(['C2', 'Ab1', 'Bb1', 'C2']):
        bass.n(i * 4, pitch(r), 110, 1.5); bass.n(i * 4 + 2, pitch(r) + 12, 100, 1.5)
    for b in (0, 4, 8, 12): k.n(b, 48, 110, 1)
    for b in (2, 6, 10): sn.n(b, 50, 100, 1)
    for b in (11, 11.25, 11.5, 11.75): sn.n(b, 50, 96, 0.25)
    cr.n(12, 64, 116, 3)
    return S


def run_victory():
    S = Score('run_victory', 'Victory', 132, 8, kind='sting', key='A', scale='major', style='all', event='victory')
    lead = S.part('Lead', 'pulse_lead', 0.05); harm = S.part('Harmony', 'pulse_harm', -0.3, -2); ar = S.part('Arp', 'sid_arp', 0.3, -3)
    bass = S.part('Bass', 'sid_saw_bass'); k = S.part('Kick', 'kick'); sn = S.part('Snare', 'snare'); cr = S.part('Crash', 'crash'); tm = S.part('Tom', 'tom')
    C = ['A', 'F#m', 'D', 'E', 'A', 'D', 'E', 'A']
    arp(ar, 0, C[:7], [0, 1, 2, 3, 2, 1, 3, 2], step=0.25, octave=4, vel=78)
    bassline(bass, 0, C[:7], 'R.O.R.O.R.O.R.OR'); bass.n(28, pitch('A1'), 110, 3)
    drums(k, 0, 7, 'x...x...x...x...'); drums(sn, 0, 7, '....x.......x...'); fill(tm, 27, 1, 52, 96)
    for b in (0, 28): cr.n(b, 64, 116, 3)
    mel(lead, 0, "A4:.5 C#5:.5 E5:.5 A5:1.5 G#5:.5 E5:.5 | F#5:1.5 E5:.5 C#5:1 A4:1 | D5:.5 F#5:.5 A5:.5 D6:1.5 C#6:.5 A5:.5 | B5:2 G#5:1 E5:1 |"
                  "A5:.5 C#6:.5 E6:.5 A6:1.5 G#6:.5 E6:.5 | F#6:1.5 E6:.5 D6:1 A5:1 | B5:.5 C#6:.5 D6:.5 E6:.5 G#6:1 B6:1 | A6:3 r:1", 108)
    harmonize(lead, harm, S, -2, 0.8)
    return S


def boss_warning():
    S = Score('boss_warning', 'Warning', 192, 2, kind='sting', key='E', scale='harmonic', style='all', event='boss_warning')
    a = S.part('Alarm', 'pulse_lead12', 0.0); b2 = S.part('Alarm2', 'pulse_harm', 0.0, -2); bass = S.part('Bass', 'sid_saw_bass')
    k = S.part('Kick', 'kick'); cr = S.part('Crash', 'crash')
    for i in range(8):
        hi = i % 2 == 0
        a.n(i, pitch('E6') if hi else pitch('A#5'), 90 + i * 3, 0.9); b2.n(i, pitch('E5') if hi else pitch('A#4'), 80 + i * 3, 0.9)
        bass.n(i, pitch('E2'), 100, 0.5); k.n(i, 48, 100 + i * 2, 0.5)
    cr.n(7, 64, 110, 2)
    return S


def power_up():
    S = Score('power_up', 'Power Up', 150, 1, kind='sting', key='C', scale='major', style='all', event='power_up')
    a = S.part('Arp', 'pulse_lead25', 0.0); b2 = S.part('Echo', 'pulse_pluck12', 0.3, -4)
    for i, n in enumerate(['C5', 'E5', 'G5', 'C6', 'E6', 'G6', 'C7']):
        a.n(i * 0.125, pitch(n), 100, 0.12 if i < 6 else 1.0); b2.n(i * 0.125 + 0.1875, pitch(n), 70, 0.12)
    return S


CUES = [title, stage_neon, stage_hard_surface, stage_low_poly, stage_toon, stage_biomech, boss, card_draft,
        game_over_sting, game_over_loop, stage_clear, run_victory, boss_warning, power_up]


def all_scores():
    return [c() for c in CUES]


# ---------------------------------------------------------------- MIDI export (type 1, editable)
GM = {'pulse_lead': 80, 'pulse_lead25': 80, 'pulse_lead12': 80, 'pulse_harm': 80, 'pulse_pluck': 81, 'pulse_pluck12': 81, 'pulse_stab': 80,
      'pulse_pad': 89, 'sid_pwm_lead': 80, 'sid_arp': 81, 'sid_saw_bass': 38, 'sid_pulse_bass': 38, 'sid_detune': 90, 'tri_bass': 33,
      'tri_lead': 79, 'psg_lead': 80, 'psg_buzz': 39, 'wav_pad': 88, 'wav_air': 91, 'fm_bell': 14, 'fm_bass': 38}
GM_DRUM = {'kick': 36, 'snare': 38, 'hat': 42, 'ohat': 46, 'crash': 49, 'tom': 45, 'metal': 37}


def _vlq(n):
    b = [n & 0x7f]; n >>= 7
    while n:
        b.append((n & 0x7f) | 0x80); n >>= 7
    return bytes(reversed(b))


def write_midi(score, path, ppq=960):
    chunks = [_vlq(0) + b'\xff\x51\x03' + struct.pack('>I', int(60e6 / score.bpm))[1:] +
              _vlq(0) + b'\xff\x58\x04' + bytes([score.bpb, 2, 24, 8]) + _vlq(0) + b'\xff\x2f\x00']
    ch = 0
    for p in score.parts:
        drum = p.voice in GM_DRUM
        c = 9 if drum else ch
        if not drum:
            ch = (ch + 1) % 16; ch = 10 if ch == 9 else ch
        ev = []
        for (b, n, v, d) in p.notes:
            n = GM_DRUM[p.voice] if drum else n
            ev.append((int(round(b * ppq)), 1, bytes([0x90 | c, n, v])))
            ev.append((int(round((b + d) * ppq)), 0, bytes([0x80 | c, n, 0])))
        nm = ('%s [%s]' % (p.name, p.voice)).encode()
        data = _vlq(0) + b'\xff\x03' + _vlq(len(nm)) + nm
        if not drum:
            data += _vlq(0) + bytes([0xC0 | c, GM[p.voice]])
        last = 0
        for t, _, e in sorted(ev, key=lambda x: (x[0], x[1])):
            data += _vlq(t - last) + e; last = t
        chunks.append(data + _vlq(0) + b'\xff\x2f\x00')
    with open(path, 'wb') as f:
        f.write(b'MThd' + struct.pack('>IHHH', 6, 1, len(chunks), ppq))
        for c in chunks:
            f.write(b'MTrk' + struct.pack('>I', len(c)) + c)


if __name__ == '__main__':
    ap = argparse.ArgumentParser(description=__doc__.split('\n')[0])
    ap.add_argument('--midi', help='folder to write <cue>.mid files into')
    ap.add_argument('--list', action='store_true')
    a = ap.parse_args()
    for s in all_scores():
        if a.list or not a.midi:
            print('%-26s %-24s %3d bpm %3d bars %6.2f s  %s' % (s.id, s.title, s.bpm, s.bars, s.seconds(), s.kind))
        if a.midi:
            os.makedirs(a.midi, exist_ok=True); write_midi(s, os.path.join(a.midi, s.id + '.mid'))
