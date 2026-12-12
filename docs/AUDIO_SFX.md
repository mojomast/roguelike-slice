# Sound effects

Every sound hook ships as a rendered `assets/audio/<hook>.ogg` (44.1 kHz mono
Vorbis q5, about 330 KB for all of them). The files are made offline from code
by `tools/sfx/`. `AudioDirector` loads them and keeps its `SfxSynth` blips only
as a fallback for a missing file.

## The renderer

| File | What it holds |
|---|---|
| `tools/sfx/dsp.py` | The toolkit: 4x-oversampled oscillators (sine, tri, saw, square, pulse, detuned stacks), FM, additive bells, white/pink/brown noise and crackle, exponential pitch sweeps, exp-decay/ADSR/swell envelopes, Butterworth and per-sample-swept SVF filters, tanh saturation, bitcrush, feedback echo, a Schroeder reverb, layering (`mix`, `seq`) and mastering. |
| `tools/sfx/hooks_combat.py` | Guns, hits, explosions and the fusion payloads. |
| `tools/sfx/hooks_events.py` | Pickups, stingers, threats and UI. |
| `tools/sfx/render_sfx.py` | Per-hook loudness targets, the CLI and the Vorbis encode. |

Mastering (`dsp.master`) cuts DC, matches each sound to its `TARGET_DB`
(the loudest 30 ms of a roughly K-weighted copy), soft-limits peaks to -1 dBFS,
trims silence below -60 dBFS and fades the tail. Each hook seeds its own RNG
from its name, and ffmpeg runs bit-exact, so a re-render gives the same bytes.

## Re-rendering

Needs Python 3 with numpy and scipy, and ffmpeg built with libvorbis (`$FFMPEG`
overrides the binary).

```
python3 tools/sfx/render_sfx.py                        # every hook
python3 tools/sfx/render_sfx.py --only shot,crit       # a few hooks
python3 tools/sfx/render_sfx.py --preview reel.ogg     # plus one reel, 0.35 s gaps
python3 tools/sfx/render_sfx.py --list                 # hooks and loudness targets
godot --headless --path . --import                     # refresh the .ogg.import files
```

The hook list is read from `AudioDirector.hook_names()`. The renderer stops if a
hook has no design or no loudness target. To add a hook, add it to
`hook_names()` with a `SfxSynth` fallback, write a `@hook` function, give it a
target and render. Commit the `.ogg` and its `.ogg.import`.

## In the game mix

`AudioDirector` plays a pool of 24 players on the `SFX` bus. It creates the bus
at runtime when the layout lacks one and applies `Settings` volumes to it.
`src/audio/sfx_mix.gd` holds the tuning tables, so you can rebalance without a
re-render:

- `GAIN_DB`: per-hook trim on top of `BASE_DB`.
- `MAX_VOICES`: how many copies of a hook can sound at once. A hook at its
  cap steals its own oldest voice.
- `MIN_GAP`: the shortest time between two plays of a hook.
- `PITCH_JITTER`: a random pitch spread for each play of a frequent sound.
  Stingers have none.

## Hooks

| Hook | Sound |
|---|---|
| `shot` | Soft pulse "pew" with a falling pitch and a little body; 47 ms. |
| `laser` | Detuned saw buzz through a closing band filter; 80 ms. |
| `rail` | Crack, then a falling FM zap over a sub thump, with a slap echo. |
| `zap` | Jittery FM arc, band-passed and lightly crushed. |
| `missile` | Rising filtered-noise whoosh over a motor saw. |
| `hit` | Triangle knock and a noise tick; 33 ms. |
| `armor` | Inharmonic metal tink. |
| `graze` | Faint high tick and a little hiss. |
| `shield_hit` | FM "bwong" with a hum under it. |
| `cancel` | Upward sine glide and sparkle as bullets dissolve. |
| `explode_small` | Crack, falling noise, triangle body, sub and a small room. |
| `explode_big` | A bigger version of the same with debris crackle and rumble, about 1 s in a large reverb. |
| `blast` | Compact boom for fusion splash damage. |
| `player_die` | Crushed falling saw stack over a big boom, with reverb. |
| `crit` | Saturated sub thunk, a high noise crack and a metallic ping. |
| `ricochet` | Metallic ping with a slight downward bend. |
| `shard` | Glassy two-partial tick; 27 ms. |
| `lance` | Bright upward saw and FM zap. |
| `wave_ring` | Soft swelling band-passed whoosh with a gliding hum. |
| `fusion_absorb` | A falling pitch cloud swells into the core, then a bright E6/B6 chime. |
| `fusion_ignite` | An A power chord glides up an octave as its filter opens, with echoing bell sparks; 0.8 s plus a tail. |
| `fusion_overload` | A distorted saw/square bass drop from 260 Hz to 32 Hz, a boom, a sub and a crash, in a large reverb; 1.2 s. |
| `capsule` | Two-note pluck, E6 to B6. |
| `power_up` | Quick C major arpeggio on a soft pulse, with a bell on top. |
| `essence` | E major bell triad with sparkles. |
| `offer` | Whoosh, then two card plucks. |
| `pick` | Two-note confirm, G5 to D6. |
| `start` | Filtered riser into a C major brass stab. |
| `win` | Arpeggio into a held C major brass chord with sparkles. |
| `lose` | Sad G to Eb to C to B phrase over a falling bass. |
| `discovery` | Rising Cmaj9 bell arpeggio into a shimmering chord: "you found a secret". |
| `new_best` | Brass fanfare G-C-E-G into a big C major chord, with a thump and sparkles. |
| `boss_warning` | Three saturated tritone alarm pulses. |
| `boss_phase` | Menacing detuned saw sweep, A1 to A3, over a brown-noise rumble. |
| `elite` | Beating high minor-second cluster over a low FM growl. |
| `ui_move` | Crisp filtered square tick. |
| `ui_confirm` | Two quick rising pulse notes. |
