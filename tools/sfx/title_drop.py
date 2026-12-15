"""Render the title sting. Run with Python 3; no sample library required."""
from array import array
from math import exp, sin, tau, tanh
from pathlib import Path
from random import Random
import sys
import wave

RATE = 44100
RNG = Random(8817)
mix = [0.0] * (3 * RATE)


def hit(when, pitch, gain, decay):
    """Falling kick, metallic partials, then a filtered noise tail."""
    low = 0.0
    for i in range(int(decay * RATE)):
        t = i / RATE
        low += 0.15 * (RNG.uniform(-1, 1) - low)
        phase = tau * pitch * (t + .087 * (1 - exp(-38 * t)))
        body = sin(phase) + .38 * sin(2 * phase) + .14 * sin(3.02 * phase)
        clang = sum(sin(tau * pitch * r * t) for r in (7, 10.51, 17.2))
        y = body + .21 * clang * exp(-18*t) + 2.6 * low * exp(-5*t)
        mix[round(when * RATE) + i] += gain * y * exp(-6*t/decay)


def sweep(start, length):
    low = 0.0
    for i in range(int(length * RATE)):
        x = i / (RATE * length)
        low += (.02 + .24*x) * (RNG.uniform(-1, 1) - low)
        mix[round(start * RATE) + i] += x*x * (.55*low + .1*sin(240*x + 360*x*x))


def render():
    # Timings match the four impacts in TitleScreen.
    for time, note in [(.30, 98), (.59, 147), (.79, 196)]:
        sweep(time-.15, .15)
        hit(time, note, .41, .37)
    sweep(.86, .46)
    hit(1.32, 49, .93, 1.43)
    hit(1.34, 196, .24, .94)
    hit(1.51, 294, .14, 1.16)
    samples = array('h')
    for i, value in enumerate(mix):
        for delay in (4939, 6511):
            echo = mix[i-delay] if i >= delay else 0.0
            samples.append(round(29000 * tanh(value + .19 * echo)))
    if sys.byteorder != 'little':
        samples.byteswap()
    path = Path(__file__).resolve().parents[2] / 'assets/audio/title_drop.wav'
    with wave.open(str(path), 'wb') as out:
        out.setparams((2, 2, RATE, 0, 'NONE', 'NONE'))
        out.writeframes(samples.tobytes())


if __name__ == '__main__':
    render()
