# MUS-STAGE-L3: Crimson Vein stage track

Level 3 used to play Iron Lattice's stage loop (`data/music/stage_hardsurface_pixel.tres`).
It now has its own original blood/flesh stage track.

- Cue: `stage_blood_flesh`, "Crimson Vein", 100 BPM, 48 bars, A Phrygian, 115.2 s loop.
- Feel: a slow lub-dub heartbeat kick, a low growling saw bass over a sub, a breathing
  choir-like pad, dripping bell arps and a sad detuned lead that answers itself. It is
  calmer and darker than the level's boss loop (`boss_blood_flesh`).
- Structure: intro (4) / A (8) / B (8) / break (8) / A again (8) / B again (8) / outro (4).
- Files: `tools/music/stage_l3_score.py` (the score as code; `--midi DIR` writes
  `assets/music/midi/stage_blood_flesh.mid`), `assets/music/stage_blood_flesh.ogg` and its
  `.import` (loop on), `data/music/stage_blood_flesh.tres`, `tests/audio/test_stage_music_l3.gd`.
- Wiring: `data/levels/level_3.tres` `music` now points at the new cue (one line).
- The rendered file is the same kind of two-pass chip render as the rest of the soundtrack
  (see docs/MUSIC.md): one loop of exactly bars x 4 beats cut from the middle so tails ring into
  the loop start, a 20 ms seam crossfade, about -17 LUFS with the true peak at or under -1 dBTP,
  Vorbis q5, 2.4 MB.
- The music is original: no quoted melody, samples, soundfonts or downloaded material.
