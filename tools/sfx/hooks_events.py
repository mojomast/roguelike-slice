"""Event sounds: pickups, musical stingers, alarms and UI.

Stingers use clean voices (soft pulse, triangle, bells, a filtered brass
stack) so they sit on top of the chiptune soundtrack without clashing.
"""
import numpy as np

from dsp import (adsr, bandpass, bell, const, echo, env_exp, exp_sweep, fm, lfo, lowpass, mix, noise, note, osc,
                 reverb, saturate, seq, supersaw, svf, swell)
from hooks_combat import click, hook, sub_thump


def chip(f, d, pw=0.25):
    """Soft pulse lead with a triangle under it and a gentle filter."""
    vib = lfo(d, 6.0, 0.004)
    tone = osc(f * vib * np.ones(len(vib)), 'pulse', pw=pw) * 0.6 + osc(const(f, d), 'tri') * 0.5
    return lowpass(tone, min(6000.0, f * 6.0)) * adsr(d, 0.003, 0.05, 0.7, min(0.08, d * 0.4))


def pluck(f, d):
    return mix((osc(const(f, d), 'tri') * env_exp(d, d * 0.9, 0.002), 0.7),
               (bell(f * 2.0, d, d * 0.5, ((1.0, 1.0), (2.0, 0.2))), 0.25))


def brass(f, d):
    """Filtered detuned saw stack with a swelling filter: fanfare lead."""
    tone = supersaw(const(f, d) * lfo(d, 5.5, 0.005), 3, 10.0)
    cut = f * (2.0 + 5.0 * adsr(d, 0.04, 0.15, 0.6, min(0.2, d * 0.4)))
    return svf(tone, cut, 0.9) * adsr(d, 0.015, 0.1, 0.8, min(0.2, d * 0.4))


def sparkle(rng, d, base='E7', count=6, spread=0.5):
    """Scattered high bell pings: the 'magic' layer."""
    names = ('C7', 'E7', 'G7', 'B6', 'D7', 'A6')
    layers = []
    for i in range(count):
        at = float(rng.uniform(0.0, spread))
        layers.append((bell(note(names[i % len(names)]), 0.3, 0.25, ((1.0, 1.0), (2.0, 0.25))), 0.2, at))
    return lowpass(mix(*layers), 9000.0)


# --- pickups and draft -----------------------------------------------------------

@hook
def capsule(rng):
    x = seq([(0.0, note('E6'), 0.07, 0.8), (0.055, note('B6'), 0.14, 0.9)], pluck)
    return mix((x, 1.0), (click(rng, 0.002, 2500.0, 7000.0), 0.15))


@hook
def power_up(rng):
    names = ('C5', 'E5', 'G5', 'C6')
    notes = [(i * 0.055, note(n), 0.08 if i < 3 else 0.3, 0.8) for i, n in enumerate(names)]
    lead = seq(notes, chip)
    shine = bell(note('C7'), 0.3, 0.25)
    return echo_room(mix((lead, 1.0), (shine, 0.2, 0.165)), 0.12)


@hook
def essence(rng):
    notes = [(0.0, note('E6'), 0.25, 0.7), (0.06, note('G#6'), 0.25, 0.7), (0.12, note('B6'), 0.3, 0.8)]
    chime = seq(notes, lambda f, d: bell(f, d, d * 0.8, shimmer=1.0))
    swoosh = bandpass(noise(0.2, rng), 3000.0, 8000.0) * swell(0.2, 2.0)
    x = mix((lowpass(chime, 9000.0), 1.0), (swoosh, 0.05), (sparkle(rng, 0.3, count=3, spread=0.2), 0.6, 0.12))
    return echo_room(x, 0.15)


@hook
def offer(rng):
    d = 0.32
    whoosh = svf(noise(d, rng, 'pink'), exp_sweep(300.0, 3000.0, d, 0.8), 1.8, 'band') * adsr(d, 0.15, 0.05, 0.5, 0.12)
    cards = seq([(0.14, note('G5'), 0.12, 0.6), (0.2, note('D6'), 0.2, 0.7)], pluck)
    return echo_room(mix((whoosh, 0.7), (cards, 1.0)), 0.1)


@hook
def pick(rng):
    x = seq([(0.0, note('G5'), 0.07, 0.8), (0.05, note('D6'), 0.16, 0.9)], lambda f, d: chip(f, d, 0.5))
    return mix((x, 1.0), (click(rng, 0.003, 1500.0, 5000.0), 0.3))


@hook
def start(rng):
    d = 0.22
    rise = svf(supersaw(exp_sweep(note('C4'), note('C5'), d, 0.7), 3, 15.0), exp_sweep(600.0, 4000.0, d), 1.2)
    rise = rise * swell(d, 1.5)
    stab = mix(*[(brass(note(n), 0.35), 0.4) for n in ('C5', 'E5', 'G5')])
    return echo_room(mix((rise, 0.5), (stab, 1.0, d), (click(rng, 0.004, 1500.0, 5000.0), 0.3, d)), 0.2)


# --- run results and secrets -----------------------------------------------------

@hook
def win(rng):
    notes = [(0.0, note('C5'), 0.12, 0.8), (0.12, note('E5'), 0.12, 0.8), (0.24, note('G5'), 0.12, 0.85)]
    lead = seq(notes, chip)
    chord = mix(*[(brass(note(n), 0.75), 0.35) for n in ('C5', 'E5', 'G5', 'C6')])
    bass = osc(const(note('C3'), 0.75), 'tri') * adsr(0.75, 0.005, 0.2, 0.6, 0.3)
    x = mix((lead, 0.9), (chord, 1.0, 0.36), (bass, 0.5, 0.36), (sparkle(rng, 0.5, count=5, spread=0.4), 0.6, 0.4))
    return reverb(x, 1.0, 0.9, 0.25, 6000.0)


@hook
def lose(rng):
    notes = [(0.0, note('G4'), 0.22, 0.8), (0.22, note('Eb4'), 0.22, 0.75), (0.44, note('C4'), 0.22, 0.7),
             (0.66, note('B3'), 0.55, 0.75)]
    lead = seq(notes, lambda f, d: chip(f, d, 0.5))
    lead = lowpass(lead, 2200.0)
    bass = seq([(0.0, note('C3'), 0.44, 0.5), (0.44, note('Ab2'), 0.77, 0.5)], lambda f, d: osc(const(f, d), 'tri') * adsr(d, 0.01, 0.1, 0.7, 0.2))
    return reverb(mix((lead, 1.0), (bass, 0.7)), 1.1, 1.0, 0.3, 4000.0)


@hook
def discovery(rng):
    # Rising Cmaj9 arpeggio over two octaves, then a shimmering bell chord.
    names = ('C5', 'E5', 'G5', 'B5', 'D6', 'E6', 'G6')
    arp = seq([(i * 0.06, note(n), 0.18, 0.6 + i * 0.04) for i, n in enumerate(names)],
              lambda f, d: bell(f, d, d, ((1.0, 1.0), (2.0, 0.3), (3.0, 0.1))))
    at = len(names) * 0.06
    chord = mix(*[(bell(note(n), 0.6, 0.55, shimmer=2.0), 0.4) for n in ('C6', 'E6', 'G6', 'B6')])
    pad = mix(*[(brass(note(n), 0.55), 0.18) for n in ('C5', 'G5')])
    x = mix((arp, 1.0), (chord, 1.0, at), (pad, 1.0, at), (sparkle(rng, 0.6, count=8, spread=0.45), 0.8, at))
    return reverb(lowpass(x, 10000.0), 1.1, 1.0, 0.3, 7000.0)


@hook
def new_best(rng):
    notes = [(0.0, note('G4'), 0.1, 0.75), (0.1, note('C5'), 0.1, 0.8), (0.2, note('E5'), 0.1, 0.85),
             (0.3, note('G5'), 0.16, 0.9)]
    lead = seq(notes, brass)
    at = 0.46
    chord = mix(*[(brass(note(n), 0.75), 0.4) for n in ('C5', 'E5', 'G5', 'C6')])
    top = chip(note('E6'), 0.75)
    bass = seq([(0.0, note('C3'), 0.3, 0.5), (at, note('C3'), 0.75, 0.6)], lambda f, d: osc(const(f, d), 'tri') * adsr(d, 0.005, 0.1, 0.7, 0.2))
    hit = sub_thump(120.0, 60.0, 0.25, 0.2)
    x = mix((lead, 0.9), (chord, 1.0, at), (top, 0.3, at), (bass, 0.7), (hit, 0.4, at),
            (sparkle(rng, 0.6, count=7, spread=0.5), 0.7, at))
    return reverb(x, 1.1, 1.0, 0.25, 6500.0)


# --- threats ---------------------------------------------------------------------

@hook
def boss_warning(rng):
    pulses = []
    for i in range(3):
        d = 0.24
        wob = exp_sweep(1.0, 0.94, d)
        tone = osc(note('A4') * wob, 'square') * 0.5 + osc(note('D#5') * wob, 'square') * 0.4
        tone = lowpass(saturate(tone, 1.5), 2600.0) * adsr(d, 0.005, 0.03, 0.85, 0.06)
        sub = osc(const(note('A2'), d), 'tri') * adsr(d, 0.005, 0.05, 0.7, 0.06)
        pulses.append((mix((tone, 1.0), (sub, 0.5)), 1.0, i * 0.34))
    return reverb(mix(*pulses), 0.9, 0.5, 0.2, 4000.0)


@hook
def boss_phase(rng):
    d = 0.95
    f = exp_sweep(note('A1'), note('A3'), d, 0.7)
    rise = supersaw(f, 3, 30.0) * 0.6 + supersaw(f * 1.5, 3, 30.0) * 0.3
    rise = saturate(svf(rise, exp_sweep(200.0, 3200.0, d, 0.8), 2.0), 2.5) * adsr(d, 0.1, 0.2, 0.9, 0.2)
    rumble = lowpass(noise(d, rng, 'brown'), 200.0) * swell(d, 1.2)
    sub = osc(const(note('A1'), d), 'sine') * adsr(d, 0.3, 0.2, 0.8, 0.2)
    return reverb(mix((rise, 1.0), (rumble, 0.5), (sub, 0.5)), 1.2, 0.9, 0.25, 4000.0)


@hook
def elite(rng):
    d = 0.6
    # A minor-second cluster beating against itself over a low swell: wrong, not loud.
    cluster = sum(osc(const(note(n) * (1.0 + 0.002 * k), d), 'sine') for k, n in enumerate(('E6', 'F6', 'B6')))
    cluster = cluster * lfo(d, 11.0, 0.5) * adsr(d, 0.05, 0.15, 0.6, 0.3)
    low = fm(const(note('E2'), d), 1.5, adsr(d, 0.1, 0.2, 0.8, 0.3) * 1.5) * adsr(d, 0.08, 0.2, 0.7, 0.3)
    return reverb(mix((lowpass(cluster, 6000.0), 0.4), (low, 0.6)), 1.0, 0.8, 0.35, 5000.0)


# --- UI --------------------------------------------------------------------------

@hook
def ui_move(rng):
    d = 0.04
    tick = lowpass(osc(const(1250.0, d), 'square'), 3500.0) * env_exp(d, 0.035, 0.0005)
    return mix((tick, 0.6), (click(rng, 0.002, 2000.0, 6000.0), 0.4))


@hook
def ui_confirm(rng):
    x = seq([(0.0, note('E5'), 0.05, 0.8), (0.045, note('B5'), 0.11, 0.9)], lambda f, d: chip(f, d, 0.5))
    return mix((x, 1.0), (click(rng, 0.003, 1500.0, 5000.0), 0.35))


def echo_room(x, amount):
    """Light slap and room for stingers that should feel 'placed', not dry."""
    return reverb(echo(x, 0.085, 0.25, amount, 5000.0, 0.15), 0.7, 0.5, amount * 1.2, 6000.0)

