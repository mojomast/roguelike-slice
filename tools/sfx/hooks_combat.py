"""Combat sounds: guns, impacts, explosions and the fusion payloads.

Each design is a function (rng) -> samples, registered under its hook name.
Loudness is set later by the per-hook target in render_sfx.py, so layer gains
here are only relative balances inside one sound.
"""
import numpy as np

from dsp import (SR, adsr, bandpass, bell, bitcrush, const, crackle, echo, env_exp, exp_sweep, fm, highpass,
                 lowpass, mix, n_samples, noise, note, osc, reverb, saturate, semis, supersaw, svf, swell)

HOOKS = {}


def hook(fn):
    HOOKS[fn.__name__] = fn
    return fn


def click(rng, dur=0.004, lo=1500.0, hi=6000.0):
    """Band-limited noise tick: the transient that makes a sound 'land'."""
    return bandpass(noise(dur, rng), lo, hi) * env_exp(dur, dur, 0.0002)


def sub_thump(f0, f1, dur, decay):
    """Pitched-down sine kick: the weight under every impact."""
    return osc(exp_sweep(f0, f1, dur, 2.5), 'sine') * env_exp(dur, decay, 0.001)


def boom(rng, dur, body_hz, sub_hz, bright=5000.0, grit=0):
    """Generic explosion core: crack + falling filtered noise + body + sub."""
    nz = noise(dur, rng, 'pink')
    nz = svf(nz, exp_sweep(bright, 180.0, dur, 2.0), 0.8) * env_exp(dur, dur * 0.8, 0.001)
    body = osc(exp_sweep(body_hz, body_hz * 0.3, dur, 2.0), 'tri') * env_exp(dur, dur * 0.45, 0.001)
    sub = sub_thump(sub_hz * 1.6, sub_hz, dur, dur * 0.6)
    crack = highpass(noise(0.03, rng), 2500.0) * env_exp(0.03, 0.025, 0.0)
    x = mix((nz, 1.0), (body, 0.55), (sub, 0.9), (crack, 0.5))
    if grit:
        x = mix((x, 0.75), (lowpass(bitcrush(x, grit, 3), 3500.0), 0.25))
    return saturate(x, 1.8)


# --- guns (frequent: short, soft, low-passed) ------------------------------------

@hook
def shot(rng):
    d = 0.06
    tone = osc(exp_sweep(1350.0, 480.0, d, 1.8), 'pulse', pw=0.3)
    tone = lowpass(tone, 3200.0) * env_exp(d, 0.05, 0.001)
    body = osc(exp_sweep(320.0, 150.0, d, 2.0), 'sine') * env_exp(d, 0.04, 0.001)
    return mix((tone, 0.55), (body, 0.6), (click(rng, 0.003, 2000.0, 5000.0), 0.25))


@hook
def laser(rng):
    d = 0.08
    f = exp_sweep(1250.0, 900.0, d, 1.5)
    tone = supersaw(f, 3, 18.0) * 0.6 + osc(f * 1.5, 'tri') * 0.3
    tone = svf(tone, exp_sweep(4200.0, 1500.0, d), 1.4) * adsr(d, 0.003, 0.03, 0.5, 0.04)
    return mix((tone, 1.0), (click(rng, 0.003), 0.15))


@hook
def rail(rng):
    d = 0.5
    zap = fm(exp_sweep(2400.0, 140.0, 0.35, 2.2), 1.5, exp_sweep(3.0, 0.3, 0.35)) * env_exp(0.35, 0.3, 0.001)
    crack = highpass(noise(0.025, rng), 3000.0) * env_exp(0.025, 0.02, 0.0)
    sub = sub_thump(110.0, 48.0, d, 0.35)
    beam = lowpass(supersaw(exp_sweep(220.0, 110.0, 0.3), 3, 20.0), 2400.0) * env_exp(0.3, 0.25)
    x = saturate(mix((zap, 0.6), (crack, 0.5), (sub, 0.9), (beam, 0.35)), 2.0)
    return echo(x, 0.09, 0.3, 0.25, 3000.0, 0.3)


@hook
def zap(rng):
    d = 0.14
    jitter = 1.0 + 0.25 * lowpass(noise(d, rng), 300.0) * 6.0
    tone = fm(1300.0 * jitter * exp_sweep(1.0, 0.45, d), 2.3, exp_sweep(4.0, 1.0, d))
    tone = bandpass(tone, 600.0, 4500.0) * env_exp(d, 0.12, 0.001)
    return mix((lowpass(bitcrush(tone, 6, 2), 5000.0), 0.8), (click(rng, 0.004, 2500.0, 7000.0), 0.3))


@hook
def missile(rng):
    d = 0.26
    whoosh = svf(noise(d, rng, 'pink'), exp_sweep(500.0, 2600.0, d, 0.8), 1.5, 'band') * adsr(d, 0.03, 0.08, 0.6, 0.12)
    motor = lowpass(osc(exp_sweep(160.0, 330.0, d, 0.7), 'saw'), 1200.0) * adsr(d, 0.01, 0.05, 0.5, 0.15)
    return mix((whoosh, 1.0), (motor, 0.35), (click(rng, 0.005, 800.0, 3000.0), 0.3))


# --- hits (frequent) -------------------------------------------------------------

@hook
def hit(rng):
    d = 0.05
    tone = osc(exp_sweep(760.0, 260.0, d, 2.0), 'tri') * env_exp(d, 0.04, 0.0005)
    nz = bandpass(noise(0.012, rng), 1200.0, 3600.0) * env_exp(0.012, 0.01, 0.0)
    return mix((tone, 0.7), (nz, 0.45))


@hook
def armor(rng):
    d = 0.08
    ping = bell(1750.0, d, 0.06, ((1.0, 1.0), (2.76, 0.45), (5.4, 0.15)))
    return mix((lowpass(ping, 6000.0), 0.7), (click(rng, 0.003, 3000.0, 8000.0), 0.35))


@hook
def graze(rng):
    d = 0.04
    tick = osc(const(2350.0, d), 'sine') * env_exp(d, 0.03, 0.001)
    hiss = bandpass(noise(0.02, rng), 3000.0, 6000.0) * env_exp(0.02, 0.018, 0.001)
    return mix((tick, 0.8), (hiss, 0.25))


@hook
def shield_hit(rng):
    d = 0.28
    tone = fm(exp_sweep(520.0, 880.0, d, 0.8), 1.41, exp_sweep(2.5, 0.4, d)) * env_exp(d, 0.25, 0.002)
    hum = osc(const(260.0, d), 'tri') * env_exp(d, 0.2, 0.002)
    fizz = bandpass(noise(0.06, rng), 2000.0, 5000.0) * env_exp(0.06, 0.05, 0.0)
    return mix((tone, 0.6), (hum, 0.4), (fizz, 0.2))


@hook
def cancel(rng):
    d = 0.26
    glide = osc(exp_sweep(1100.0, 2300.0, d, 1.3), 'sine') * env_exp(d, 0.24, 0.003)
    sparkle = bell(note('E7'), d, 0.18, ((1.0, 1.0), (2.0, 0.3)), 1.0)
    dust = bandpass(noise(d, rng), 4000.0, 9000.0) * env_exp(d, 0.15)
    return lowpass(mix((glide, 0.55), (sparkle, 0.3, 0.04), (dust, 0.08)), 7000.0)


# --- explosions ------------------------------------------------------------------

@hook
def explode_small(rng):
    d = 0.42
    x = boom(rng, d, 170.0, 55.0, 5000.0, grit=8)
    return reverb(x, 0.6, 0.35, 0.18)


@hook
def explode_big(rng):
    d = 1.0
    core = boom(rng, d, 120.0, 42.0, 6500.0, grit=7)
    debris = highpass(crackle(0.8, rng, 260.0, 0.003), 1500.0) * env_exp(0.8, 0.7)
    rumble = lowpass(noise(d, rng, 'brown'), 160.0) * adsr(d, 0.02, 0.2, 0.6, 0.7)
    x = mix((core, 1.0), (debris, 0.35, 0.05), (rumble, 0.6))
    return reverb(x, 1.2, 0.9, 0.3, 3500.0)


@hook
def blast(rng):
    d = 0.3
    x = boom(rng, d, 150.0, 60.0, 4000.0, grit=9)
    return reverb(x, 0.5, 0.25, 0.12)


@hook
def player_die(rng):
    d = 1.2
    fall = svf(supersaw(exp_sweep(820.0, 55.0, 0.9, 0.9), 3, 25.0), exp_sweep(5000.0, 300.0, 0.9), 1.2) * env_exp(0.9, 0.95, 0.003)
    fall = lowpass(bitcrush(fall, 6, 3), 4000.0)
    core = boom(rng, 0.9, 110.0, 40.0, 5500.0)
    x = mix((core, 1.0), (fall, 0.45))
    return reverb(x, 1.3, 1.0, 0.32, 3500.0)


@hook
def crit(rng):
    d = 0.36
    knock = osc(exp_sweep(400.0, 120.0, 0.06), 'tri') * env_exp(0.06, 0.05)
    thunk = saturate(mix((sub_thump(150.0, 48.0, d, 0.22), 1.0), (knock, 0.8)), 2.5)
    crack = highpass(noise(0.03, rng), 3500.0) * env_exp(0.03, 0.025, 0.0)
    ping = bell(2900.0, 0.2, 0.15, ((1.0, 1.0), (2.41, 0.4)))
    return reverb(mix((thunk, 1.0), (crack, 0.55), (lowpass(ping, 6000.0), 0.22, 0.004)), 0.5, 0.3, 0.15)


# --- fusion payloads -------------------------------------------------------------

@hook
def ricochet(rng):
    d = 0.08
    f = exp_sweep(2500.0, 1900.0, d, 1.2)
    ping = sum(osc(f * r, 'sine') * a for r, a in ((1.0, 1.0), (2.37, 0.35), (3.91, 0.12)))
    ping = lowpass(ping, 6000.0) * env_exp(d, 0.07, 0.0005)
    return mix((ping, 0.6), (click(rng, 0.003, 2500.0, 7000.0), 0.3))


@hook
def shard(rng):
    d = 0.045
    glass = bell(2650.0, d, 0.035, ((1.0, 1.0), (1.51, 0.4), (2.63, 0.15)))
    return mix((lowpass(glass, 6500.0), 0.7), (click(rng, 0.002, 3000.0, 7000.0), 0.2))


@hook
def lance(rng):
    d = 0.16
    f = exp_sweep(1500.0, 2800.0, d, 2.0)
    tone = supersaw(f, 3, 15.0) * 0.5 + fm(f * 0.5, 3.0, exp_sweep(2.0, 0.2, d)) * 0.5
    tone = svf(tone, exp_sweep(6000.0, 2500.0, d), 1.6) * env_exp(d, 0.14, 0.001)
    return mix((tone, 1.0), (click(rng, 0.003, 3000.0, 8000.0), 0.3))


@hook
def wave_ring(rng):
    d = 0.32
    whoosh = svf(noise(d, rng, 'pink'), exp_sweep(380.0, 2200.0, d, 0.9), 2.2, 'band') * adsr(d, 0.08, 0.06, 0.7, 0.18)
    hum = osc(exp_sweep(280.0, 560.0, d), 'sine') * adsr(d, 0.06, 0.05, 0.6, 0.2)
    return mix((whoosh, 1.0), (hum, 0.25))


@hook
def fusion_absorb(rng):
    pull = 0.42
    # Suck-in: a falling pitch cloud that swells to the core, then a bright chime.
    cloud = sum(osc(exp_sweep(semis(1800.0, k * 5), 500.0, pull, 0.6), 'sine') for k in range(3)) / 3
    air = svf(noise(pull, rng, 'pink'), exp_sweep(5000.0, 700.0, pull), 1.2, 'band')
    suck = mix((cloud, 0.5), (air, 0.6)) * swell(pull, 2.5)
    chime = mix((bell(note('E6'), 0.5, 0.45, shimmer=1.0), 0.6), (bell(note('B6'), 0.5, 0.35), 0.3, 0.03))
    thud = sub_thump(140.0, 70.0, 0.12, 0.1)
    x = mix((suck, 0.7), (lowpass(chime, 8000.0), 0.75, pull), (thud, 0.5, pull))
    return reverb(x, 0.8, 0.6, 0.25, 6000.0)


@hook
def fusion_ignite(rng):
    d = 0.85
    # Power chord (root, fifth, octave) gliding up into place as the filter opens.
    glide = exp_sweep(0.5, 1.0, 0.28, 2.0)
    glide = np.concatenate([glide, np.ones(n_samples(d) - len(glide))])
    chord = sum(supersaw(note(n) * glide, 3, 14.0) for n in ('A2', 'E3', 'A3')) / 3
    chord = svf(chord, exp_sweep(350.0, 5000.0, d, 1.6), 1.1) * adsr(d, 0.02, 0.25, 0.65, 0.35)
    chord = saturate(chord, 2.2)
    sparks = mix(*[(bell(note(n), 0.35, 0.3), 0.25, 0.18 + 0.07 * i)
                   for i, n in enumerate(('E6', 'A6', 'C#7', 'E7', 'A6'))])
    sub = sub_thump(90.0, 55.0, d, 0.6)
    x = mix((chord, 1.0), (lowpass(echo(sparks, 0.11, 0.35, 0.4, 6000.0, 0.2), 9000.0), 1.0), (sub, 0.5))
    return reverb(x, 1.0, 0.8, 0.25, 6000.0)


@hook
def fusion_overload(rng):
    d = 1.25
    # Riser stab, then a distorted bass drop with a crash on the downbeat.
    drop_f = exp_sweep(260.0, 32.0, d, 2.2)
    drop = supersaw(drop_f, 3, 30.0) * 0.6 + osc(drop_f, 'square') * 0.4
    drop = lowpass(saturate(drop * env_exp(d, 1.1, 0.002), 4.0), 1800.0)
    drop = mix((drop, 0.8), (lowpass(bitcrush(drop, 5, 4), 2500.0), 0.3))
    crash = highpass(noise(d, rng), 3000.0)
    crash = bandpass(crash, 3000.0, 11000.0) * env_exp(d, 0.9, 0.001)
    crash = crash * (1.0 + 0.4 * osc(const(7.0, d), 'sine'))
    core = boom(rng, 0.8, 120.0, 38.0, 7000.0, grit=6)
    sub = sub_thump(70.0, 30.0, d, 0.9)
    x = saturate(mix((drop, 0.9), (crash, 0.35), (core, 0.8), (sub, 0.9)), 1.6)
    return reverb(x, 1.3, 1.0, 0.3, 4000.0)
