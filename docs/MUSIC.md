# Music: the Shotty Pew Pew 2 soundtrack

A chiptune score: 2A03-style pulse leads, SID triangle, pulse, saw and noise, an AY/YM
(PSG49) square, and a touch of wavetable and FM where it helps. It was written as code
(`tools/music/capsule_score.py`) and rendered with an offline chip-synth renderer's
built-in chip engines, using our own instrument settings and no factory samples or presets.

## Cues

| Cue (`data/music/<id>.tres`) | Title | Use | Tempo | Bars | Length |
|---|---|---|---|---|---|
| `title` | Capsule Drive | Title screen loop | 132 | 32 | 58.2 s |
| `stage_neon_synthwave` | Neon Reef | Level 1 (neon synthwave): arpeggios, driving saw bass, PWM lead | 140 | 64 | 109.7 s |
| `stage_hardsurface_pixel` | Iron Lattice | Hard-surface pixel levels: NES-style march, pulse duet, triangle bass | 150 | 64 | 102.4 s |
| `stage_blood_flesh` | Crimson Vein | Level 3 blood/flesh: slow heartbeat kick, growling saw bass, choir pad, bell drips, sad detuned lead | 100 | 48 | 115.2 s |
| `stage_lowpoly_flat` | Facet Drift | Low-poly flat levels: airy Lydian, triangle lead, FM bells, sparse beat | 104 | 48 | 110.8 s |
| `stage_toon_cel` | Ink & Bounce | Toon cel levels: bouncy shuffle, oom-pah bass, offbeat stabs | 156 | 64 | 98.5 s |
| `stage_biomech` | Marrow Engine | Biomech levels: Phrygian, detuned leads, buzzing PSG bass, metal hits | 96 | 40 | 100.0 s |
| `boss` | Core Warden | Shared boss loop (fallback when a level sets no `boss_music`) | 168 | 48 | 68.6 s |
| `boss_neon_synthwave` | Reef Warden | Level 1 boss: neon synthwave (156 bpm, 40 bars) | 156 | 40 | 61.5 s |
| `boss_hardsurface_pixel` | Lattice Siege | Level 2 boss: hard-surface pixel march | 164 | 40 | 58.5 s |
| `boss_blood_flesh` | Vein Choir | Level 3 boss: blood-flesh choir | 126 | 40 | 76.2 s |
| `boss_toon_cel` | Ink & Bounce (Boss) | Level 4 boss: toon cel bounce | 176 | 36 | 49.1 s |
| `boss_biomech` | Marrow Engine (Boss) | Level 5 boss: biomech engine | 108 | 40 | 88.9 s |
| `card_draft` | Deal Me In | Draft between sectors | 100 | 24 | 57.6 s |
| `game_over_sting` | Game Over (Sting) | Run lost | 96 | 3 | 7.5 s |
| `game_over_loop` | Game Over | After the sting | 76 | 16 | 50.5 s |
| `stage_clear` | Sector Clear | Sector cleared | 150 | 4 | 6.4 s |
| `run_victory` | Victory | Run won | 132 | 8 | 14.5 s |
| `boss_warning` | Warning | Boss warning (2.5 s, the stage's warning time) | 192 | 2 | 2.5 s |
| `power_up` | Power Up | Optional sting (not wired; the SFX hook covers pickups) | 150 | 1 | 1.7 s |

Loops are cut to exactly `bars x 4` beats from the middle of a two-pass render, so
reverb and delay tails ring into the loop start, and the seam is crossfaded over
20 ms into the audio that really precedes the loop point. The whole OGG loops
(`loop_offset = 0`). Loops are levelled to about -15 LUFS (some sit lower to keep
true peak under -1 dBTP), stings to about -14 LUFS.

## How the game picks music

- `MusicDef` (`src/audio/music_def.gd`): one cue (stream, loop or sting, tempo, bars,
  art style, `hold_queue`).
- `SoundtrackDef` (`data/music/soundtrack.tres`): which cue plays for each moment,
  plus `by_style` (stage loop per art style).
- `LevelDef.music` / `LevelDef.boss_music`: a level's own loops. Level 1 uses
  `stage_neon_synthwave`. A new level for another art style sets
  `music = data/music/stage_<style>.tres` and
  `boss_music = data/music/boss_<style>.tres`, no code.
- `MusicDirector` (the `Music` node in `audio.tscn`) listens to the EventBus only:

  | Event | Music |
  |---|---|
  | state `title` | title loop |
  | `sector_started` | the level's stage loop |
  | `boss_warning` | warning sting, then the boss loop |
  | `boss_spawned` | boss loop (waits for the warning to finish) |
  | `sector_cleared` | stage-clear sting, then the draft loop |
  | state `draft` | draft loop |
  | `run_ended` | victory sting then title, or game-over sting then game-over loop |
  | `player_died` | ducks the Music bus by 12 dB for 1 s |

  Music plays on a `Music` bus (created at runtime if the bus layout has none),
  ready for the Settings volume slider (UI-1).

Temporary ducking is applied through `MusicGain`, which combines the current
volume setting with active cue/death attenuation. Repeated cues refresh their
own attenuation instead of stacking it. Changing volume or reapplying settings
during a duck updates the base immediately; the duck returns to that new level
when it ends. Typing transitions do not change the base music volume. Removing
an audio director releases its attenuation without undoing another active duck.

### Level -> boss loop

| Level | Boss cue |
|---|---|
| 1 Neon Reef (`level_1`) | `boss_neon_synthwave` |
| 2 Iron Lattice (`level_2`) | `boss_hardsurface_pixel` |
| 3 Crimson Vein (`level_3`) | `boss_blood_flesh` |
| 4 Cel Shock (`level_4`) | `boss_toon_cel` |
| 5 Hive Forge (`level_5`) | `boss_biomech` |

Each level sets `LevelDef.boss_music` to its row's cue. The shared `boss` cue
stays the fallback for any level without its own `boss_music`.

## Editing the score

```
python3 tools/music/capsule_score.py --list               # cues, tempo, length
python3 tools/music/capsule_score.py --midi assets/music/midi
```

Each cue is a Python function using small helpers (`mel` for melody text such as
`"A4:.5 C5:.5 E5:1"`, `arp`, `bassline`, `drums`, `harmonize`, `swing`). The MIDI files
in `assets/music/midi/` open in any DAW or tracker (voices map to General MIDI, drums
on channel 10). Rendering the OGGs needs the offline chip-synth renderer on the composer's machine. The
render step isn't in this repo, so changing a cue means re-rendering it there.

## Licence

The score, MIDI and rendered audio are part of this repository and under its MIT
licence. The renderer's licence lets rendered productions be distributed freely. The
audio uses only its synth engines with our own settings: no factory samples,
multisamples or presets are embedded or redistributed.
