# MUS-BOSS-L5: Marrow Engine boss loop

Status: done. The cue, MIDI, OGG, MusicDef and tests are in place; the named
tests and the whole GUT suite pass.

## Cue

- **Id:** `boss_biomech` (`data/music/boss_biomech.tres`)
- **Display name:** Marrow Engine (Boss)
- **Tempo:** 108 BPM
- **Meter:** 4/4, with a syncopated 7/8-feel metal/PSG pattern inside the bar
- **Key:** C# Phrygian (the level 5 biomech key)
- **Bars / length:** 40 bars, 88.9 s loop
- **Kind:** loop, `loop_offset = 0` (the whole OGG loops)
- **Style:** biomech

This is deliberately different from the shared `boss` cue (Core Warden, E
harmonic, 168 BPM) and from the level's stage loop (`stage_biomech`, 96 BPM).
The boss cue has a slower, heavier pulse, a different tonic and chord walk, a
buzzy 16th-note PSG bass, detuned saw leads with a fifth/octave ghost, and
mechanical metal hits instead of the stage cue's drone-and-tick texture.

## Structure

| Bars | Section | Material |
|---|---|---|
| 0-3 | Intro | Root pulse, metal hits, low drone |
| 4-15 | A1 | Main Phrygian theme (A / B phrases) over the gallop bass |
| 16-23 | B | Higher, aggressive lead; double-kick feel and detuned ghost |
| 24-27 | Break | Half-time bass, tom fill and metal stabs |
| 28-35 | A2 | A / B themes return with harmony + ghost |
| 36-39 | Outro | Turnaround back into the intro at the loop seam |

Voices are chip-style: pulse/PSG buzz bass, triangle sub, detuned saw lead,
pulse harmony, pulse pad drone, and noise/metal percussion. The score is written
with the helpers from `tools/music/capsule_score.py` and rendered with
`tools/sfx/dsp.py`; no external renderer is involved.

## Rendering

The render is deterministic (fixed per-part seeds, two passes, exact bar cut,
20 ms circular seam crossfade, RMS ~ -15 dBFS, peak ~ -1.1 dBFS, 44.1 kHz
stereo Vorbis q5). To regenerate the MIDI and OGG:

```sh
python3 tools/music/boss_l5_score.py --midi assets/music/midi
python3 tools/music/boss_l5_score.py --render assets/music/boss_biomech.ogg
```

The script needs Python 3 with numpy + scipy and an ffmpeg with libvorbis, as
`tools/sfx/render_sfx.py` does. In this sandbox the system `python3` had neither
numpy nor scipy, so the render was run from a throwaway `/tmp` virtualenv with
those packages. That is a build-time tool only; no dependency or addon was added
to the repo. ffmpeg/libvorbis were already installed.

After rendering, Godot reimports the OGG. The committed
`assets/music/boss_biomech.ogg.import` sets `loop=true`, `loop_offset=0`,
`bpm=108.0`, `beat_count=160`, `bar_beats=4`, matching the other music cues.

## Tests

- `tests/audio/test_boss_music_l5.gd`
  - `test_boss_l5_music_def_loads`
  - `test_boss_l5_stream_is_a_looping_ogg`
  - `test_boss_l5_loop_length_matches_bpm_and_bars`
- Targeted run: `timeout 600 tools/run_tests.sh -gselect=test_boss_music_l5.gd`
  -> 3/3 passed.
- Whole suite: `timeout 900 tools/run_tests.sh`
  -> 1402 tests, 1399 passing, 3 pending (RenderingDevice GPU tests), exit 0.

## Originality

The melody, harmony, bassline, rhythms and arrangement were composed from
scratch for this ticket. No existing song is quoted or imitated; there are no
samples, soundfonts or downloaded material, and the music render used no
network.

## Left / notes

- `LevelDef.boss_music` is intentionally untouched; wiring this cue to level 5
  belongs to the later WIRE-MUSBOSS ticket.
- No existing file was edited. Only the leased new files were created.

## Final render (MR.INDIA)

The shipped `assets/music/boss_biomech.ogg` was re-rendered from this score with the offline chip-synth renderer's built-in chip engines, the same way as the rest of the soundtrack (see docs/MUSIC.md): a two-pass render, one loop of exactly bars x 4 beats cut from the middle so tails ring into the loop start, a 20 ms seam crossfade, levelled to about -15 LUFS with true peak at or under -1 dBTP, Vorbis q5. Length 88.88 s. The `--render` path in the score script is a numpy fallback synth for machines without the chip-synth renderer; it was not used for the shipped file.
