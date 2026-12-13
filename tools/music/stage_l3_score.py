#!/usr/bin/env python3
"""Stage music for level 3, "Crimson Vein": an original blood/flesh stage loop.

The score is code, written with the small helpers from `tools/music/capsule_score.py`
(imported, never edited). A slow 100 BPM, 48-bar loop in A Phrygian: a lub-dub heartbeat
kick, a low growling saw bass, a breathing choir-like pad, bell-like drips and a sad
detuned lead that answers itself. It is calmer and darker than the boss loop of the same
level, and deliberately different from the Iron Lattice stage track.

    python3 tools/music/stage_l3_score.py --midi assets/music/midi

Only the standard library is needed for the MIDI export. The whole cue is original: no
quoted melody, samples, soundfonts or downloaded material.
"""
import argparse
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)

from capsule_score import (  # noqa: E402
    Score, mel, arp, bassline, drums, pad, harmonize, swing, fill, write_midi,
)

CUE_ID = 'stage_blood_flesh'
TITLE = 'Crimson Vein'
BPM = 100
BARS = 48
KEY = 'A'
SCALE = 'phrygian'
STYLE = 'blood_flesh'

# One chord per bar. Counts: 4 + 8 + 8 + 8 + 8 + 8 + 4 = 48.
INTRO = ['Am', 'Am', 'Bb', 'Am']
A = ['Am', 'Bb', 'Am', 'Gm', 'Am', 'Bb', 'F', 'E']
B = ['F', 'Gm', 'Am', 'Bb', 'F', 'Gm', 'E', 'E']
BREAK = ['Am', 'Am', 'Bb', 'Bb', 'Gm', 'Gm', 'E', 'E']
A2 = ['Am', 'Bb', 'Am', 'Gm', 'Dm', 'Bb', 'E', 'E']
B2 = ['F', 'Gm', 'Am', 'Bb', 'Dm', 'Bb', 'E', 'Am']
OUTRO = ['Am', 'Bb', 'Am', 'Am']
PLAN = INTRO + A + B + BREAK + A2 + B2 + OUTRO


def stage_l3():
    """Return the 48-bar Crimson Vein stage loop as a Score."""
    S = Score(CUE_ID, TITLE, BPM, BARS, key=KEY, scale=SCALE, style=STYLE, event='stage')

    choir = S.part('Choir', 'wav_pad', -0.1, -1.0)
    air = S.part('Air', 'wav_pad', 0.2, -7.0)
    growl = S.part('Growl', 'sid_saw_bass', 0.0, -1.0)
    sub = S.part('Sub', 'tri_bass', 0.0, -3.0)
    drip = S.part('Drip', 'fm_bell', 0.30, -4.0)
    arpv = S.part('Vein', 'sid_arp', -0.25, -7.0)
    lead = S.part('Lead', 'sid_detune', 0.10, -2.0)
    low = S.part('LeadLow', 'sid_detune', -0.20, -8.0)
    kick = S.part('Heart', 'kick', 0.0, 0.0)
    wet = S.part('Wet', 'snare', 0.15, -5.0)
    tick = S.part('Tick', 'hat', 0.25, -7.0)
    tom = S.part('Tom', 'tom', -0.1, -4.0)
    crash = S.part('Crash', 'crash', -0.2, -6.0)

    pad(choir, 0, PLAN, octave=4, vel=50, gate=0.99)
    pad(air, 16, PLAN[4:], octave=5, vel=30, gate=0.99)

    bassline(sub, 0, PLAN, 'R---------------', octave=1, vel=90, gate=0.99)
    bassline(growl, 0, INTRO, 'R-------------R-', octave=2, vel=92, gate=0.95)
    bassline(growl, 16, A, 'R--R--R-R--R-R--', octave=2, vel=104, gate=0.90)
    bassline(growl, 48, B, 'R-R-R---R-R-5---', octave=2, vel=102, gate=0.92)
    bassline(growl, 80, BREAK, 'R-------R-------', octave=2, vel=94, gate=0.97)
    bassline(growl, 112, A2, 'R--R--R-R--R-R--', octave=2, vel=106, gate=0.90)
    bassline(growl, 144, B2, 'R-R-R---R-R-5---', octave=2, vel=104, gate=0.92)
    bassline(growl, 176, OUTRO, 'R-------R-------', octave=2, vel=96, gate=0.97)

    # Slow dripping bells, sparse in the intro and the break, busier later.
    arp(drip, 0, INTRO, [4, None, None, None, 2, None, None, None], step=0.5, octave=5, vel=62, gate=0.6)
    arp(drip, 80, BREAK, [4, None, 2, None, 5, None, None, None], step=0.5, octave=5, vel=58, gate=0.6)
    arp(arpv, 48, B, [0, None, 1, None, 2, None, 1, None], step=0.5, octave=4, vel=56, gate=0.7)
    arp(arpv, 144, B2, [0, None, 1, None, 2, None, 1, None], step=0.5, octave=4, vel=58, gate=0.7)

    # The sad lead: a question in A, an answer in B, a falling line in the break.
    QA = ("A4:1.5 Bb4:.5 A4:1 E4:1 | D5:2 C5:1 Bb4:1 | A4:1.5 Bb4:.5 C5:1 D5:1 | E5:3 r:1 |"
          "A4:1.5 Bb4:.5 A4:1 E4:1 | D5:2 E5:1 F5:1 | E5:2 D5:1 C5:1 | Bb4:2 A4:2")
    QB = ("C5:1 F5:1 E5:1 C5:1 | D5:1.5 Bb4:.5 G4:2 | A4:1 C5:1 E5:2 | F5:2 E5:1 D5:1 |"
          "C5:1 F5:1 A5:1 G5:1 | F5:2 D5:1 Bb4:1 | E5:1 G#4:1 B4:1 E5:1 | E5:4")
    mel(lead, 16, QA, 90, gate=0.96)
    mel(lead, 48, QB, 94, gate=0.96)
    harmonize(lead, low, S, -2, 0.70, start=48, end=80)
    mel(lead, 80, "E5:4 | E5:4 | D5:4 | D5:4 | Bb4:4 | Bb4:4 | G#4:4 | B4:4", 80, gate=0.99)
    mel(lead, 112, QA, 96, gate=0.96)
    harmonize(lead, low, S, -2, 0.70, start=112, end=144)
    mel(lead, 144, QB, 98, gate=0.96)
    harmonize(lead, low, S, -2, 0.70, start=144, end=176)
    mel(lead, 176, "A4:2 Bb4:1 A4:1 | E4:4 | A4:2 C5:1 B4:1 | A4:4", 84, gate=0.99)

    # Heartbeat: a soft lub-dub every bar, stronger in the verses.
    drums(kick, 0, BARS, 'X..x............', step=0.25, vel=96, dur=0.22)
    drums(kick, 16, 8, 'X..x....X..x....', step=0.25, vel=100, dur=0.22)
    drums(kick, 112, 8, 'X..x....X..x....', step=0.25, vel=100, dur=0.22)
    drums(wet, 16, 16, '........x.......', vel=70)
    drums(wet, 112, 16, '........x.......', vel=74)
    drums(tick, 48, 8, 'x.x.x.x.x.x.x.x.', vel=48)
    drums(tick, 144, 8, 'x.x.x.x.x.x.x.x.', vel=50)
    swing(tick, 0.58, 0.5)
    for b in (15, 47, 79, 111, 143, 175):
        fill(tom, b, 1, 50, 88)
    for b in (16, 48, 112, 144):
        crash.n(b, 64, 96, 2.5)
    return S


def main():
    ap = argparse.ArgumentParser(description='Crimson Vein stage loop (level 3)')
    ap.add_argument('--midi', metavar='DIR', help='write the editable MIDI file into DIR')
    args = ap.parse_args()
    score = stage_l3()
    if args.midi:
        os.makedirs(args.midi, exist_ok=True)
        path = os.path.join(args.midi, CUE_ID + '.mid')
        write_midi(score, path)
        print('wrote', path)
    else:
        print('%s: %d bars at %d BPM (%.1f s)' % (score.title, score.bars, score.bpm, score.seconds()))


if __name__ == '__main__':
    main()
