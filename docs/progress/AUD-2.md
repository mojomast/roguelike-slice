# AUD-2 progress: chiptune soundtrack and MusicDirector

## Done
- 14 cues composed in `tools/music/capsule_score.py`, rendered with an offline chip-synth renderer's chip
  engines (2A03 pulse, SID, PSG49, Wyvern, FM) and committed as OGG Vorbis (q5) in
  `assets/music/`, with editable MIDI in `assets/music/midi/`.
- `MusicDef`, `SoundtrackDef`, `MusicDirector`, `LevelDef.music`/`boss_music`; level 1 plays
  Neon Reef. Tests: `tests/audio/test_music_director.gd`.

## Left
- Listening pass by a human (mix balance and melodies were checked by measurement only:
  loudness, true peak, seam continuity, cue lengths).
- AUD-1: intensity layers (stems) on top of the director.
- Levels 2-5 should set `music` to their style's loop when their LevelDefs land.
- UI-1 should drive the `Music` bus volume.
