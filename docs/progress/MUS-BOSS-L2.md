# MUS-BOSS-L2: boss loop for level 2 "Iron Lattice" ("Lattice Siege")

## Done

- `tools/music/boss_l2_score.py`: new, self-contained cue + renderer. It imports
  the helpers from `tools/music/capsule_score.py` (`Score`, `mel`, `arp`,
  `bassline`, `drums`, `pad`, `harmonize`, `swing`, `fill`, `write_midi`) without
  editing that file, defines `boss_l2()` -> `Score` (`id boss_hardsurface_pixel`,
  `event boss`, `style hardsurface_pixel`, 40 bars), and has `main()` with
  `--midi DIR` (writes `boss_hardsurface_pixel.mid` via `write_midi`) and
  `--render OUT.ogg` (writes the loop OGG).
- `assets/music/midi/boss_hardsurface_pixel.mid`: type-1 MIDI, same voice/GM
  mapping and drum-on-channel-10 layout as the rest of the soundtrack.
- `assets/music/boss_hardsurface_pixel.ogg`: 44.1 kHz stereo Vorbis q5,
  58.54 s, 1.11 MB, RMS -15.0 dBFS, decoded peak -1.37 dBFS (under -1 dBFS).
- `assets/music/boss_hardsurface_pixel.ogg.import`: `loop=true`,
  `loop_offset=0`, `bpm=164.0`, `beat_count=160`, `bar_beats=4` (same shape as
  `boss.ogg.import`).
- `data/music/boss_hardsurface_pixel.tres`: `MusicDef` like the other cues
  (`id &"boss_hardsurface_pixel"`, display name "Lattice Siege", `kind &"loop"`,
  `loop_offset 0`, `bpm 164`, `bars 40`, `art_style "hardsurface_pixel"`,
  `hold_queue false`).
- `tests/audio/test_boss_music_l2.gd` (+ Godot-generated `.uid`) with exactly:
  - `test_boss_l2_music_def_loads`
  - `test_boss_l2_stream_is_a_looping_ogg`
  - `test_boss_l2_loop_length_matches_bpm_and_bars`

No existing file was edited. In particular `capsule_score.py`,
`data/music/soundtrack.tres`, the level data and the existing assets are
untouched; `LevelDef.boss_music` is left for the WIRE-MUSBOSS ticket.

## The cue

- **Tempo:** 164 BPM, 4/4, 40 bars (160 beats), 58.54 s loop.
- **Key:** B natural minor, with A# (raised leading tone) over the F# chords in
  the bridge and ending for a tense harmonic-minor edge.
- **Style:** hard-surface pixel NES march. Two pulse channels in duet (25% and
  50% duty), triangle bass on a 16th-note march figure, noise-channel drums
  (kick, snare with ghost notes, hats, crash, tom fills).
- **Structure:**
  - bars 0-3 intro: bass + marching kit, pulse pickup on the last bar.
  - bars 4-11 A: solo pulse lead over Bm-G-A-F# (heroic rising motif).
  - bars 12-19 A': the second pulse joins a diatonic third below (duet).
  - bars 20-27 B: syncopated bridge over G-A-F#-Bm-Em-F#-Bm-F#, A# over F#.
  - bars 28-31 break: long held pulse notes, bass and kit thinner, tom fill.
  - bars 32-39 A'' + ending: duet a third above, cadence down to Bm.
- **Why it is distinct:** it is in B minor at 164 BPM with a pulse duet and a
  triangle-bass march. The shared boss loop ("Core Warden") is in E harmonic
  minor at 168 BPM with a saw bass and a 16th arpeggio; level 2's stage loop is
  in D minor at 150 BPM with a single 25% pulse lead. No melodic or rhythmic
  material is shared with either.
- **Render:** a two-pass stereo render of the score with the repository's SFX
  toolkit (`tools/sfx/dsp.py`, chip oscillators/envelopes/noise), cut to exactly
  40 bars from the second pass so tails ring into the loop head, seam crossfaded
  over 20 ms, RMS-matched to about -15 dBFS with peak headroom for Vorbis, then
  encoded with ffmpeg/libvorbis q5. Per-voice seeds are fixed, so renders are
  deterministic.
- **Originality:** the composition is 100% original: it was written as code for
  this cue, with no samples, soundfonts, quoted melodies or downloaded material.

## How to re-render

Needs Python 3 with numpy and scipy (the same toolchain as
`tools/sfx/render_sfx.py`) and ffmpeg built with libvorbis. From the repo root:

```
python3 tools/music/boss_l2_score.py --midi assets/music/midi
python3 tools/music/boss_l2_score.py --render assets/music/boss_hardsurface_pixel.ogg
godot --headless --path . --import
```

`--list` prints the cue summary without writing anything. Editing `boss_l2()`
changes the MIDI and the OGG together; the `.import` params and the `MusicDef`
only need changing if the tempo or bar count changes.

## Test results

- `timeout 600 tools/run_tests.sh -gselect=test_boss_music_l2.gd`
  - 3/3 tests pass, 20 asserts.
- `timeout 900 tools/run_tests.sh` (whole suite)
  - 325 scripts, 1402 tests, 1399 passing, 0 failing, 3 GPU tests pending
    (`RenderingDevice is not available` in this headless sandbox), 57764
    asserts, about 698 s. `test_results/junit.xml` reports `failures="0"`.

## Assumptions / left

- The OGG loops the whole file (`loop_offset 0`) like every other loop cue;
  `MusicDirector` sets the stream's `loop` flag from `MusicDef.is_loop()`.
- The cue is not yet assigned to level 2; WIRE-MUSBOSS sets
  `LevelDef.boss_music = data/music/boss_hardsurface_pixel.tres`.
- `docs/MUSIC.md`'s cue table is not updated by this ticket (it owns no docs
  outside `docs/progress/`).

## Final render (MR.INDIA)

The shipped `assets/music/boss_hardsurface_pixel.ogg` was re-rendered from this score with the offline chip-synth renderer's built-in chip engines, the same way as the rest of the soundtrack (see docs/MUSIC.md): a two-pass render, one loop of exactly bars x 4 beats cut from the middle so tails ring into the loop start, a 20 ms seam crossfade, levelled to about -15 LUFS with true peak at or under -1 dBTP, Vorbis q5. Length 58.53 s. The `--render` path in the score script is a numpy fallback synth for machines without the chip-synth renderer; it was not used for the shipped file.
