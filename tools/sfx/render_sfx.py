#!/usr/bin/env python3
"""Render every AudioDirector sound hook to assets/audio/<hook>.ogg.

Python 3 + numpy + scipy, and ffmpeg built with libvorbis. Designs live in
hooks_combat.py and hooks_events.py; dsp.py is the synthesis toolkit. Each
sound is mastered to its loudness target below (peak 30 ms RMS, dBFS), soft
limited, trimmed and faded, then encoded 44.1 kHz mono Vorbis q5.

    python3 tools/sfx/render_sfx.py                       # all hooks
    python3 tools/sfx/render_sfx.py --only shot,hit       # some hooks
    python3 tools/sfx/render_sfx.py --preview /tmp/reel.ogg   # plus a reel
    python3 tools/sfx/render_sfx.py --list                # hooks and targets

Renders are deterministic: every hook seeds its own RNG from its name.
Re-run Godot's import pass afterwards so the .ogg.import files update.
"""
import argparse
import os
import re
import subprocess
import sys
import tempfile
import zlib

import numpy as np
from scipy.io import wavfile

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)

from dsp import SR, loudness_db, master  # noqa: E402
from hooks_combat import HOOKS  # noqa: E402
import hooks_events  # noqa: E402,F401  (registers the event hooks)

ROOT = os.path.dirname(os.path.dirname(HERE))
OUT_DIR = os.path.join(ROOT, 'assets', 'audio')
DIRECTOR = os.path.join(ROOT, 'src', 'audio', 'audio_director.gd')
FFMPEG = os.environ.get('FFMPEG', 'ffmpeg')
REEL_GAP = 0.35

# Loudness targets (dBFS, peak 30 ms RMS). Frequent sounds sit low so a
# stream of them never fatigues; big events get the headroom.
TARGET_DB = {
    'shot': -23.0, 'laser': -21.0, 'hit': -21.0, 'graze': -26.0, 'shard': -24.0, 'ricochet': -22.0,
    'armor': -21.0, 'zap': -19.0, 'lance': -18.0, 'missile': -19.0, 'wave_ring': -20.0, 'cancel': -19.0,
    'shield_hit': -15.0, 'rail': -12.0, 'crit': -13.0, 'blast': -14.0, 'explode_small': -13.0,
    'explode_big': -9.0, 'player_die': -10.0, 'fusion_overload': -9.0, 'fusion_ignite': -12.0,
    'fusion_absorb': -14.0, 'capsule': -17.0, 'power_up': -15.0, 'essence': -16.0, 'offer': -17.0,
    'pick': -17.0, 'start': -15.0, 'win': -13.0, 'lose': -14.0, 'discovery': -13.0, 'new_best': -12.0,
    'boss_warning': -12.0, 'boss_phase': -12.0, 'elite': -16.0, 'ui_move': -22.0, 'ui_confirm': -18.0,
}


def director_hooks():
    """Hook names exactly as AudioDirector.hook_names() lists them."""
    src = open(DIRECTOR, encoding='utf-8').read()
    body = re.search(r'func hook_names\(\)[^\n]*\n(.*?)\n\n', src, re.S).group(1)
    body = re.sub(r'#[^\n]*', '', body)
    return re.findall(r'"([a-z0-9_]+)"', body)


def render(name):
    rng = np.random.default_rng(zlib.crc32(name.encode('utf-8')))
    return master(HOOKS[name](rng), TARGET_DB[name])


def encode(samples, path):
    pcm = (np.clip(samples, -1.0, 1.0) * 32767.0).astype(np.int16)
    with tempfile.TemporaryDirectory() as tmp:
        wav = os.path.join(tmp, 'in.wav')
        wavfile.write(wav, SR, pcm)
        # bitexact keeps the Ogg stream serial and tags stable between renders.
        subprocess.run([FFMPEG, '-y', '-loglevel', 'error', '-i', wav, '-ar', str(SR), '-ac', '1',
                        '-c:a', 'libvorbis', '-q:a', '5', '-fflags', '+bitexact', '-flags:a', '+bitexact',
                        '-map_metadata', '-1', path], check=True)


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument('--only', help='comma-separated hooks to render')
    ap.add_argument('--preview', help='also write one reel of the rendered hooks to this path')
    ap.add_argument('--out', default=OUT_DIR, help='output folder (default assets/audio)')
    ap.add_argument('--list', action='store_true', help='list hooks and targets, render nothing')
    args = ap.parse_args()

    names = director_hooks()
    missing = [n for n in names if n not in HOOKS or n not in TARGET_DB]
    if missing:
        sys.exit('No design or loudness target for: %s' % ', '.join(missing))
    if args.list:
        for n in names:
            print('%-16s %6.1f dB' % (n, TARGET_DB[n]))
        return
    if args.only:
        wanted = [s.strip() for s in args.only.split(',') if s.strip()]
        unknown = [w for w in wanted if w not in names]
        if unknown:
            sys.exit('Not AudioDirector hooks: %s' % ', '.join(unknown))
        names = [n for n in names if n in wanted]

    os.makedirs(args.out, exist_ok=True)
    reel = []
    total = 0
    for n in names:
        x = render(n)
        path = os.path.join(args.out, n + '.ogg')
        encode(x, path)
        size = os.path.getsize(path)
        total += size
        print('%-16s %5d ms  peak %5.1f dB  loud %5.1f dB  %6.1f KB'
              % (n, len(x) * 1000 // SR, 20 * np.log10(np.abs(x).max() + 1e-12), loudness_db(x), size / 1024))
        reel += [x, np.zeros(int(REEL_GAP * SR))]
    print('%d sounds, %.1f KB' % (len(names), total / 1024))
    if args.preview:
        os.makedirs(os.path.dirname(os.path.abspath(args.preview)), exist_ok=True)
        encode(np.concatenate(reel), args.preview)
        print('reel -> %s' % args.preview)


if __name__ == '__main__':
    main()
