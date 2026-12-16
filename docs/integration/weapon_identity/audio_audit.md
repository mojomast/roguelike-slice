# WI-AUDIO-AUDIT — weapon audio inventory, gaps and bounded layered plan

Reviewed 2026-12-16 on `/home/mojo/projects/pew-identity`, base
`3fa0b009616b94841800a673b160b78c43ddbd61` (`gameplay/weapon-identity`, descended
from merged Bullet Ballet `136fbc7b`). This was a read-only source/audio audit.
No source, resource, asset or test file was edited, no Godot/import/test run was
started, and no commit/push was made. Only the existing Python SFX tests and
read-only signal/audition analysis in `/tmp/opencode/wi-audio-audit/` were run.
GUT evidence quoted for existing tests is from the committed progress notes and
was not re-executed here.

**Listening status: PENDING — no human listening verification exists or was
performed.** The environment has no audio device (`/dev/snd` absent), no display
(`DISPLAY`/`WAYLAND_DISPLAY` empty), and `ffplay`/`ffmpeg` exist but cannot be
heard by a model. Numerical signal measurements and rendered WAVs are not
listening evidence.

## 1. Executive findings

1. **The count is 70 WAVs, not 72 assets in the manifest:** 70 `.wav` files
   (56 weapon files = 4 recipes × 14; 14 modifier files = 7 recipes × 2) plus
   `manifest.json` and `README.md` = 72 files in `assets/audio/weapons/`;
   1,654,184 bytes of WAV (1,677,314 bytes including metadata), under the 6 MB
   budget. There are **zero `.import` files** in that folder, while the runtime
   loads them with `ResourceLoader.exists/load`.
2. **Design ≠ rendered ≠ wired.** `tools/sfx/weapon_recipes.json` has 11 recipes
   × 12 layer designs = 132 designs; only 70 files are committed; and only
   **10 of the 70 WAVs are referenced by the game runtime** (3 Overdrive
   `finish_*` release files, 6 weaver behavior accents, and one generic
   `charge_threshold` sample from `solar_lance`). Attack, body, element, tail,
   reflect, overload, charge start/sustain, and every `v2` file are unreachable
   from the game; 4 archetype recipes (including all 14 `chrono_fracture` files)
   are only reachable from the developer audition scene/export.
3. **Coverage is 4/12 archetypes.** Only `mirror_engine`, `solar_lance`,
   `graviton_well`, `chrono_fracture` have recipes/assets. The eight pending
   archetypes (`blood_bloom`, `orbital_foundry`, `phase_guillotine`,
   `prismatic_choir`, `singularity_driver`, `storm_harvester`,
   `thunder_cathedral`, `void_anchors`) have no recipe, no WAV and no hook.
   All 12 ArchetypeDefs declare `audio_recipe = &"archetype_<id>"`, but no
   recipe/file has that name (only the four bare ids exist).
4. **Modifier coverage is narrow and not driven by the modifier catalog.**
   `data/modifier_families/*.tres` has 35 modifier choices mapped to 32 distinct
   `audio_accent` keys. Only 4 keys (`split`, `chain`, `homing`, `returning`)
   have same-named accent recipes; 28 have no asset; 3 existing recipes
   (`ricochet`, `pierce`, `perfect_reflect`) are legacy names not used by
   `audio_accent`. The runtime maps only six legacy layer ids through
   `AudioDirector.WEAVE_ACCENTS`; it never reads `audio_accent`, family slots,
   stacks, evolution or synergy state. `perfect_reflect` is authored but never
   loaded or played.
5. **No loop lifecycle exists.** `charge_sustain` is flagged `loop: true` in
   JSON/manifest, but `AudioDirector` only stores `AudioStream` in `_streams`,
   never sets `loop_mode`, never loads the layer, and has no loop start/stop
   owner. Pause/modal/swap/typing/exit leave no audio retirement path. Rail
   staged charge has no audio event at all.
6. **Real defects found while auditing** (details in §6): double music ducking
   between `MusicDirector` (`player_died`, -12 dB/1 s absolute bus write) and
   `AudioDirector`'s `DuckPlanner` (`player_die` priority 90, -9 dB delta bus
   write); variation-label off-by-one (`assets __v1/__v2` vs audition
   `variation 0..3`); peak-only layer normalization causing clipping in every
   reference mix; and existing tests hard-coding 4 weapons/11 recipes/70 files,
   so new coverage cannot land without an explicitly named test-contract update.
7. **No gameplay-RNG violation found in the current code:** `AudioDirector`
   uses its own seeded `_rng`; `VoiceBudget.varied_pitch` only consumes the
   caller's RNG; rail pitch jitter is a deterministic position hash. New work
   must keep that boundary and prove it.

## 2. Inventory and evidence status

Legend used below: **S** source exists only; **T** unit checked; **I** runtime
integration/wiring checked (source/headless); **A** actual human listening;
**H** human playtest. A later column never follows from T or S.

| Piece | Files / counts | Status and evidence |
|---|---|---|
| Weapon recipes | `tools/sfx/weapon_recipes.json`: 11 recipes (4 weapon, 7 modifier) × 12 layers = 132 layer designs; default variations 4; seeds 11041/22073/33199/44711 + modifiers 55001–55007 | **S/T**: Python `test_weapon_composer.py` 4/4 passed in this audit |
| Composer | `tools/sfx/weapon_composer.py` (standard-library only, 4× peak-normalised WAV composer, 2 ms edge fade, 30 ms sustain crossfade) | **T** |
| Committed weapon assets | `assets/audio/weapons/`: 70 WAVs (16-bit mono 44.1 kHz) + `manifest.json` + `README.md`; 0 `.import`; no duplicate SHA-256 among 70 | **T** (Python `test_render_weapon_audio.py` 3/3 passed), **I** only 10 WAVs loaded by runtime, **A** pending |
| Legacy SFX | `assets/audio/*.ogg`: 37 OGG + 37 `.import`; `tools/sfx/dsp.py`, `hooks_combat.py`, `hooks_events.py`, `render_sfx.py`; `AudioDirector.hook_names()` 37; 9 synth-only streams (`ballet_chime`, `drive_*` ×4, `typing_*` ×5) | **S/T/I**; all 37 hook names have rendered OGG per `test_sfx_bank` |
| Audio director / mix | `src/audio/audio_director.gd` (24-player pool; 46 base streams + 10 weapon-layer hooks = 56 streams), `sfx_mix.gd`, `duck_planner.gd`, `voice_budget.gd`, `voice_budget_probe.gd` | **I** subset; duck ownership conflict and loop gaps open |
| Music | `src/audio/music_director.gd`, `data/music/*.tres`, `assets/music/`; `MUSIC.md` says mix checked by measurement only | **T/I**; human listening pending per `docs/progress/AUD-2.md` |
| Audition harness | `src/audio/audition/audition_plan.gd`, `weapon_audition.gd/.tscn`; `tools/sfx/audition_export.py`; `test_audition_plan.gd`, `tests/...`; Python `test_audition_export.py` 1/1 | **T** (Python passed here); dev scene headless no-op, not exercised here; **A** pending |
| Docs/status | `docs/AUDIO_SFX.md` describes only legacy OGG; weapon set only in folder README; `docs/evolution/STATUS.md` says 70 WAVs "not played in game yet (WIRE-AUD)" which is stale versus BB-audio's subset wiring | Needs reconciliation by parent |

### 2.1 Committed set shape and signal-level observations

Counts from `manifest.json` and `audit_signals.py` (raw numbers in
`/tmp/opencode/wi-audio-audit/signals.json`):

| Layer | Files | Duration range (s) | RMS dBFS range | Spread | Notes |
|---|---:|---:|---:|---:|---|
| attack | 8 | 0.08–0.17 | -17.78…-15.24 | 2.53 dB | v1+v2 for 4 weapons |
| body | 4 | 0.18–0.36 | -16.13…-12.78 | 3.34 dB | v1 only |
| element | 4 | 0.24–0.52 | -21.40…-13.48 | 7.92 dB | one archetype-specific sample each; no element-id recipes |
| accent | 18 | 0.06–0.16 | -17.79…-13.78 | 4.01 dB | 4 weapon accents + 7 modifiers ×2 |
| charge_start | 4 | 0.30–0.42 | -14.38…-10.58 | 3.80 dB | never loaded |
| charge_sustain | 4 | 0.40–0.44 | **-6.30…-4.76** | 1.54 dB | loop flag true, 8–10 dB hotter than attack/impact; never looped |
| charge_threshold | 4 | 0.15–0.20 | -18.84…-15.99 | 2.85 dB | only solar_lance v1 loaded, as a global side hook |
| release | 4 | 0.28–0.42 | -20.76…-13.45 | 7.31 dB | 3 of 4 loaded as Overdrive finish; chrono unreferenced |
| impact | 8 | 0.16–0.32 | -23.08…-12.56 | **10.53 dB** | v1+v2; never loaded |
| tail | 4 | 0.36–0.58 | -20.04…-16.88 | 3.16 dB | never loaded |
| reflect | 4 | 0.18–0.46 | -19.83…-15.62 | 4.21 dB | v1; never loaded |
| overload | 4 | 0.62–0.77 | -14.48…-10.83 | 3.66 dB | v1; never loaded |

- **Loudness is peak-normalised, not loudness-matched:** every layer's peak is
  -1.0 dBFS, leaving RMS spreads up to 10.5 dB within a layer and sustain
  loops around -5 dBFS RMS (vs attack around -16 dBFS). The legacy OGG renderer
  uses per-hook loudness targets in `render_sfx.py`; the weapon composer does
  not. See §6 for the clipped audition package result.
- **Loop seams:** all four `charge_sustain` files have join-delta / local-step
  ratios 0.71–1.96 and pass the existing seam test; `graviton_well` head/tail
  RMS differs by ~3.1 dB (-8.87 vs -5.74 dBFS), which numerical tests allow but
  could be audible. No listening claim.
- **Variations:** spectral centroids of v1/v2 differ by <1% (e.g. mirror attack
  1542.9 vs 1551.2 Hz); raw phase-sensitive waveform correlation can be near
  -1 (e.g. graviton attack -0.999) and is not a perceptual metric. All 70 files
  have unique bytes; cross-weapon waveform correlations are near zero.
- **Tool split:** legacy OGG uses numpy/scipy `dsp.py` (oversampled oscillators,
  Butterworth/SVF, Schroeder reverb, mastering/loudness); weapon WAVs use a
  separate standard-library `weapon_composer.py` with one-pole filters, no
  reverb and peak normalisation. `docs/AUDIO_SFX.md` only documents the legacy
  path.

### 2.2 Existing tests rerun by this audit (Python only)

```
python3 -B -m unittest tools/sfx/test_render_weapon_audio.py -v   # 3/3 OK
python3 -B -m unittest tools/sfx/test_audition_export.py -v       # 1/1 OK
python3 -B -m unittest tools/sfx/test_weapon_composer.py -v       # 4/4 OK
```

Named existing tests: `test_rendered_set_matches_manifest_and_recipes`,
`test_render_is_byte_identical_and_unclipped`,
`test_sustain_loops_are_seamless_and_size_budget_holds`,
`test_export_is_deterministic_and_reports_clipping`,
`test_every_recipe_has_all_twelve_layers`,
`test_render_is_deterministic_and_unclipped`,
`test_variations_differ_but_share_identity`, `test_sustain_loop_is_seamless`.
The audition export test explicitly asserts `clipped_samples > 0` for dense
combat, so "clipping is expected" is currently encoded as a contract.

Existing GUT audio/rail/charge checks (not run here, from source/progress
notes): `tests/audio/test_ballet_weapon_audio.gd` (4),
`tests/audio/test_voice_budget.gd` (3), `test_voice_budget_wiring.gd` (3),
`test_audio_director.gd` (2), `test_audio_director_ducking.gd` (3),
`test_sfx_bank.gd`, `test_audition_plan.gd` (2),
`tests/rearview/test_rail_weapons.gd` audio tests
(`test_laser_uses_authored_sound_at_bounded_cadence_and_stops_on_release`,
`test_rail_uses_authored_fire_sound_once_per_volley_and_explicit_sound_takes_priority`,
`test_missile_plays_authored_impact_pitch_only_after_contact`),
`tests/weapons/charge/test_charge_wiring.gd` (5), and
`tests/ui/test_ballet_juice.gd`.

## 3. Actual runtime wiring and live weapon/rail facts

### 3.1 AudioDirector

- `src/audio/audio_director.gd:273-338` builds 46 base stream keys (37 legacy
  hooks with `audio/<hook>.ogg` overrides where imported, plus 9 synth-only
  keys), then loads **10 weapon-layer hooks** via `_load_weapon_layer(...,
  "v1")`:
  - `finish_mirror_engine`, `finish_solar_lance`, `finish_graviton_well` ←
    `<recipe>__release__v1.wav` (`FINALE_RECIPES`, lines 15, 332-333);
  - `weave_split`, `weave_ricochet`, `weave_pierce`, `weave_chain`,
    `weave_homing`, `weave_returning` ← `<recipe>__accent__v1.wav`
    (`WEAVE_ACCENTS`, lines 16-19, 334-335);
  - `charge_threshold` ← `solar_lance__charge_threshold__v1.wav`, after first
    seeding it from synth `drive_ready` (lines 336-338).
- The loader uses only `v1`; there is no variation table, no `v2`, no other
  layers, no manifest validation at runtime, and no `loop_mode`/loop player.
  Because no `.import` files are committed, a clean checkout must run Godot
  import before `ResourceLoader.exists` returns true; otherwise those hooks
  fall back to synth `drive_ready`/`drive_finish` or stay unloaded.
- Every new `_streams` key must also be added to
  `VoiceBudgetProbe.HOOK_TIERS`: `test_voice_budget_wiring.gd` iterates
  `audio._streams.keys()` and asserts membership. Unknown hooks default to tier
  6 routine impact. Do **not** add weapon WAV hooks to
  `AudioDirector.hook_names()` casually: `test_sfx_bank.gd` asserts every
  `hook_names()` entry has an `assets/audio/<hook>.ogg` OggVorbis override.
- `play_at_time` (lines 149-185) applies per-hook legacy `SfxMix.MIN_GAP`
  throttle, `DuckPlanner.request`, `VoiceBudget.request`, then legacy per-hook
  `MAX_VOICES` slot selection, pitch jitter from the audio-only `_rng`, gain
  `BASE_DB (-6) + SfxMix.gain_db + volume_db`. New weapon layer hooks have no
  `SfxMix.GAIN_DB/MAX_VOICES/MIN_GAP/PITCH_JITTER` entries, so they default to
  gain 0, 3 voices, 45 ms gap, 0 jitter unless tables are extended.
- Event hooks (lines 347-387): `sound_requested`; pickups; draft; run
  start/end; boss warning; weave; overdrive changed/finished; fusion discovered;
  essence; best; elite; and typing cues (`typing_letter_ok`, `typing_mistake`,
  `typing_word_done`, `typing_phrase_done`, `typing_combo_tier`). Overdrive
  finish resolves `finish_<archetype>` only if loaded, else synth
  `drive_finish` with pitch 1.5 at >=30 converted. `_on_weave` accents only the
  first newly added behavior id; reorders/losses do not re-accent; no
  `combo_id`, family, evolution or synergy is read.

### 3.2 Side-view weapon facts

- All 28 shipped `data/weapons/*.tres` have **no explicit `sound` field** (empty
  default). `WeaponSystemFire.fire` (`src/weapons/weapon_system_fire.gd:50-59`)
  plays the muzzle VfxDef, emits `player_fired`, plays explicit `w.sound` if
  set, and relies on VfxDef `sound` blocks for firing/impact audio:
  `muzzle_shot`→`shot`, `laser_beam`/`ripple_muzzle`→`laser`, `rail_shot`→`rail`,
  `chain_arc`→`zap`, `missile_launch`→`missile`, `hit_spark`→`hit`,
  `explode_missile`→`explode_small` (pitch 1.25), etc. Across 62 VfxDefs there
  are 29 sound blocks using 23 distinct legacy hooks. All are generic legacy
  sounds, not build/archetype layers.
- `WeaponSystem._on_charge_stage` (`src/weapons/weapon_system.gd:97-104`) is the
  only charge audio: on every positive stage edge it emits
  `EventBus.sound_requested("charge_threshold", 1.0 + 0.15*(stage-1))`. That
  uses one fixed `solar_lance` charge_threshold sample for stages 1/2/3, has no
  start/sustain loop/threshold distinction, cancellation/decay is silent, and
  release has no release/overload cue. CombatKit's legacy dedicated charge
  shares the same wiring; manual/auto/fire-latch semantics come from
  `ChargeWiring`.
- `WeaponSystem._exit_tree` cancels charge; swap cancellation is installed by
  `WeaponRack.commit_swap` calling `charge_cancel` (bound to
  `WeaponSystem.cancel_charge(&"swap")`); modal/pause callers call
  `world.feel.kit.cancel_charge(&"modal"/&"pause")` in
  `RunController._set_typing_modal` and input handling. Modal/typing/pause do
  **not** notify audio; `cancel_charge` returns events locally, not EventBus.
- `CombatKit` parry/reflect (`src/combat/combat_kit.gd:14,156-163,254-272`)
  plays VFX `bullet_cancel` (legacy hook `cancel`) and optional hit-stop; it has
  no reflect/perfect-reflect sound request. `VoiceBudgetProbe` reserves hooks
  `reflect`, `perfect_reflect`, `charge_complete` at tier 3, but no streams or
  requests exist for them.

### 3.3 Rail/runtime weapon facts

- `src/rearview/rail_weapon_style.gd:109-159` resolves a single firing cue:
  explicit `WeaponDef.sound` first (currently none), else the first sound block
  in `muzzle_vfx` then `beam_vfx`, with `SfxMix.min_gap` throttle and beam
  cadence `BEAM_SOUND_GAP = 0.12`. It emits only `EventBus.sound_requested(hook,
  pitch)`. Impact/burst VfxDefs forward their sound block via
  `RailWeaponFire.burst`/`effect_sound`. This restored generic legacy hooks
  (`shot`/`laser`/`rail`/`zap`/`missile`/`explode_small`), not weapon identity
  layers. Rail tests cover those generic hooks and explicit priority.
- `RailWeapons.charge_wiring` is created in `bind` (`rail_weapons.gd:35,78,93-94`);
  its `stage_changed` signal is **not connected to audio**, so rail staged
  charge is silent apart from ordinary firing. `step`/`cancel_charge`/`close`
  call `charge_wiring.cancel(...)` but only emit local signals; `close()`
  resets local audio timestamps and clears pools. Rear EXIT calls `weapons.step`
  with a non-ACTIVE phase (clears beams/charge) and `finish()` calls `close()`
  after DONE (`rear_view_mode.gd:151-183`). Parent campaign flight reflect
  emits no reflect cue (only `shield_hit` on shield absorption and
  `explode_small` on kill in `campaign_flight.gd`).
- Side and rail `weave_changed` both exist: side `WeavePresenter.update`
  (`weave_presenter.gd:41`) and rail `_sync_loadout` (`rail_weapons.gd:162-172`)
  emit compact summary, distinct layer ids, combo id. `AudioDirector._on_weave`
  only recognizes the six legacy ids above.

### 3.4 Existing lifecycle signals and gaps

| Lifecycle | Existing event(s) | Current audio behavior | Missing for loop ownership |
|---|---|---|---|
| Swap | `EventBus.weapon_swap_requested` (intent), `weapon_rack_changed(active, lines, flash)` (announce), `ChargeWiring.charge_cancelled` (local) | `RunController` plays `power_up` + `fusion_absorb` VFX; no build swap sound | Retire leaving build's sustain/loop on actual swap commit, not refused/cooldown intent; reset old profile owner; new build starts clean |
| Modal (shop/boon/results) | `EventBus.prompt_open_changed(open)` (`run_meta_panel.gd`/`run_arcade_panel.gd`), `state_changed("draft"/"route"/"ended"/"continue"/"bonus")` | `RunController` cancels charge gameplay; no audio stop | Stop weapon sustain loops on open; do not restart until new charge/build fact |
| Pause | `EventBus.pause_toggled(paused)`, `SceneTree.paused` | `AudioDirector._process` runs `PROCESS_MODE_ALWAYS` and keeps stepping duck clock; players inherit ALWAYS; charge gameplay is canceled by RunController | Stop/retire weapon loops on pause; keep music/warning behavior; no frozen loop audible under pause menu |
| Typing | `EventBus.typing_segment_started/ended`, letter/mistake/word/phrase/combo; typing cues synth-only | Typing cues play; no segment-start loop stop; `_phrase` only advances when not paused | Stop weapon loops on segment start; preserve all five typing cues and voice tiers; do not resume stale loop on end |
| Rail exit/return/abort | `rear_view_mode` transition to EXIT, `weapons.step` cleanup, `finish()->close()`, `CampaignTunnel` close, `tunnel_camera_changed` | Rail style stops new requests; no EventBus loop stop; `close()` has no audio hook | Same owner lease must retire on EXIT and close/rebind; old build cannot inherit loop state |
| Run end/sector change | `run_started`, `run_ended`, `sector_started`, `sector_cleared`, `player_died` | Music reacts; SFX only reset `_weave_ids`/phrase/drive flags on run start | Retire all owned loops on run end/sector clear/player death/exit; reset profile revision/hash state |

### 3.5 Music/warning preservation baseline and double-duck defect

- `AudioDirector.HOOK_CHANNEL` / `HOOK_PRIORITY` put `boss_warning` (70) and
  `boss_phase` (70) on `boss_stinger` with `MAX_VOICES=1`; `player_die` (90),
  `win`/`lose` (80), `new_best` (70), `discovery` (60) on `voice` channel cap
  3; only priority >= `DuckPlanner.DUCK_MIN_PRIORITY` (50) lowers the music bus
  by -9 dB (attack 0.08 s, release 0.4 s). VoiceBudget tiers: 1 critical
  warning (cap 3, protected), 2 player damage (cap 3, protected), 3 reward (4),
  4 weapon identity (6), 5 modifier (5), 6 routine impact (6), 7 cosmetic (6),
  global 24; coalescing window 0.04 s; stealing only removes victim tier >=
  incoming and never tires 1/2.
- `MusicDirector` (`src/audio/music_director.gd:96-101,222-227,409-410`)
  independently handles `EventBus.player_died` by writing the **Music bus
  absolute** volume to `_pre_duck_db - 12` for 1 s, then restoring
  `_pre_duck_db`. `AudioDirector` also reacts to the `player_die` sound (played
  by `player_death` VfxDef sound block) by transforming the same Music bus by
  delta through `DuckPlanner` (-9 dB for the stream length). Both write the
  same bus without tracking each other's offset, so a real death can apply
  stacked ducking and restore to the wrong base (+/- offset) depending on
  timing. Existing tests exercise `MusicDirector` alone or `AudioDirector`
  alone, so they do not catch the interaction. This needs one bus writer and a
  named regression test before new mixing work. Preserve the existing warning
  queue/sting behavior (`boss_warning` holds boss loop; `boss_spawned` queues
  boss music; `sector_cleared` holds draft; etc; see `docs/MUSIC.md`).

## 4. 12-archetype coverage map

Category columns are the requested sound dimensions. Symbols:
`W` = committed WAV for this archetype recipe (`W2` = also has v2 variation,
which is currently never loaded); `L` = loaded/reachable in current runtime;
`D` = recipe design exists only; `S` = shared asset/hook (not archetype
specific); `—` = absent. Runtime reachability is listed for the archetypes that
have assets; all eight pending rows share the same `—` except shared modifier
accents and Overdrive synth fallback noted below.

| Archetype (element / delivery; charge/reflect affinity; evolutions) | attack | body | sustain | element | modifier | charge 3 stages | impact | reflection | evolution | synergy | Overdrive |
|---|---|---|---|---|---|---|---|---|---|---|---|
| **Mirror Engine** (`mirror`/`capture`; 1/2; Parallax Choir, Silver Eventide) | `W2` | `W` | `W` loop (unused) | `W` | `S` 6 accents + archetype `W` | `W` ×3; `L` generic solar threshold only | `W2` | `W` + `S perfect_reflect`; none loaded | `—` | `—` | `W release L finish_mirror_engine` |
| **Solar Lance** (`solar`/`beam`; 2/0; Heliocentric Oath, Corona Requiem) | `W2` | `W` | `W` loop (unused) | `W` | `S` 6 accents + archetype `W` | `W` ×3; `L` threshold (also generic side hook) | `W2` | `W`; none loaded | `—` | `—` | `W release L finish_solar_lance` |
| **Graviton Well** (`gravity`/`anomaly`; 1/0; Perihelion Engine, Tidal Cathedral) | `W2` | `W` | `W` loop (unused) | `W` | `S` 6 accents + archetype `W` | `W` ×3; `L` generic solar threshold only | `W2` | `W`; none loaded | `—` | `—` | `W release L finish_graviton_well` |
| **Chrono Fracture** (`chrono`/`replay`; 2/1; Palimpsest Protocol, Last Tuesday Paradox) | `W2` | `W` | `W` loop (unused) | `W` | `S` 6 accents + archetype `W` | `W` ×3; `L` generic solar threshold only | `W2` | `W`; none loaded | `—` | `—` | `W release` **not loaded** |
| **Blood Bloom** (`biological`/`mark`; 0/0; Pollen Front, Nectar) | `—` | `—` | `—` | `—` | `S` shared only | `—` | `—` | `—` | `—` | `—` | `—` |
| **Orbital Foundry** (`kinetic`/`construct`; 0/0; Bulwark, Vanguard) | `—` | `—` | `—` | `—` | `S` shared only | `—` | `—` | `—` | `—` | `—` | `—` |
| **Phase Guillotine** (`phase`/`plane`; 0/0; Aftercut, Dash Edge) | `—` | `—` | `—` | `—` | `S` shared only | `—` | `—` | `—` | `—` | `—` | `—` (`finish_phase_guillotine` absent → synth `drive_finish`) |
| **Prismatic Choir** (`light`/`prism`; 0/0; Drifting Glass, Spectrum) | `—` | `—` | `—` | `—` | `S` shared only | `—` | `—` | `—` | `—` | `—` | `—` (synth fallback) |
| **Singularity Driver** (`gravity`/`charge`; 2/0; Critical Mass, Remnant) | `—` | `—` | `—` | `—` | `S` shared only | `—` | `—` | `—` | `—` | `—` | `—` (synth fallback) |
| **Storm Harvester** (`electric`/`graze`; 0/0; Razor Air, Thunderclap) | `—` | `—` | `—` | `—` | `S` shared only | `—` | `—` | `—` | `—` | `—` | `—` |
| **Thunder Cathedral** (`electric`/`chain`; 0/2; Long Hymn, Reprise) | `—` | `—` | `—` | `—` | `S` shared only | `—` | `—` | `—` | `—` | `—` | `—` (synth fallback) |
| **Void Anchors** (`void`/`field`; 0/0; Triangulation, Implosion) | `—` | `—` | `—` | `—` | `S` shared only | `—` | `—` | `—` | `—` | `—` | `—` |

Notes:
- All 12 defs are in `data/archetypes/` (4) or `data/archetypes_pending/` (8),
  and each has two `evolutions` entries (24 ids total); none has an audio asset
  or runtime cue. Zero archetype behaviors are attached to live
  `WeaponBuild`/`WeaponSystem` per `SCORECARD.md`/`WI-RUNTIME-AUDIT` scope.
- `music`/`visual` identity is separate; the four existing recipes correspond
  to the four catalog ArchetypeDefs, not to all live weapon definitions (28
  `data/weapons/*.tres` use legacy hooks).
- `S` modifier assets: 7 recipes (`split`, `ricochet`, `pierce`, `chain`,
  `homing`, `returning`, `perfect_reflect`), 2 accent variations each; only 6
  hooks loaded (`perfect_reflect` not). `S` Overdrive fallback uses synth
  `drive_finish` tier 3, not a rendered WAV.
- 14 named weave combos in `data/layers/combos/` have no synergy audio; 6
  element ids (`bleed,burn,freeze,poison,shock,void`) have no element recipes;
  `ModifierCatalog` 35 choices / 32 `audio_accent` keys have 4 exact-name
  matches and 28 missing assets. See `/tmp/opencode/wi-audio-audit/before/` for
  the machine-rendered before package (4/12 archetypes, 28 WAVs).

## 5. Target contract: bounded per-build layered profile

The runtime owner/planner supplies build facts; audio resolves a bounded,
immutable **WeaponAudioProfile** once per build revision/signature (swap,
draft, fusion, evolution, synergy, sector restore). No gameplay state or RNG is
read or written by audio; no per-shot allocation/FX graph; reuse `AudioDirector`
24-player pool and `VoiceBudget`/`DuckPlanner` (AudioDirector remains the sole
SFX voice/mix owner).

### 5.1 Profile inputs and bounds

- **Input** (new semantic facts from runtime/rail, or existing signals where
  sufficient): `build_revision:int`, `active_slot:int`, `archetype_id`,
  `element_id`, `delivery_id`, `movement_id`, `transformation_id`,
  `element_ids`/`trigger_ids` (bounded distinct lists with stacks if needed),
  `evolution_ids` (0..2 per archetype, capped by contract), `synergy_ids` (named
  combo id/signature), `profile_signature:String` (canonical sorted picks).
- **Resolution** is a pure deterministic function cached by signature; it
  produces for each cue kind a small ordered list of layer references
  `{recipe, layer, variation_policy, tier, gain_db, min_gap_s, coalesce_key,
  loop:bool}`. Bounds per profile: one base archetype; ≤1 element; ≤1
  delivery/movement/transformation each; ≤3 element families; ≤3 trigger
  families; ≤1 evolution cue; ≤1 synergy cue; max **6 one-shot layers per
  fire/impact/charge cue** (including ≤2 modifier accents) and **one loop
  lease per owner**. Missing recipe falls back to a documented legacy hook
  once per cue (never unknown-hook spam).
- **Canonical vocabulary:** retain the existing 12 layer names for archetype
  recipes and add explicit `evolution` and `synergy` layers (or equivalent
  pinned names) for one-shot evolution/synergy cues; preserve the 12 existing
  `charge_start`, `charge_sustain` (only loop), `charge_threshold`, `release`,
  `overload`, `reflect`, `attack/body/element/accent/impact/tail` semantics.
  Modifier accent ids resolve through a bounded alias map from
  `ModifierCatalog`'s 32 `audio_accent` keys (or production adds recipes for
  all keys); do not silently reuse legacy hook names (`reflect`, `impact`,
  `graze`, `charge`, `swap`) without namespacing. `ArchetypeDef.audio_recipe`
  (`archetype_<id>`) resolves to the production recipe key/id by one explicit
  resolver, covered by a contract test.

### 5.2 Cue mapping and variation/coalescing

| Gameplay fact | Layers (bounded) | Tier / behavior |
|---|---|---|
| Fire/volley (one per trigger/volley; not per option/pellet) | `attack` + optional `body` + `element` + ≤2 modifier accents + optional `tail` | tier 4 identity layers, tier 5 accents, tier 7 tail; coalesce same key within 40 ms; repeat min gap per layer; one fire cue regardless of option count |
| Accepted damage contact | `impact` (+ optional element/trigger accent; legacy `armor`/`hit` only if no profile impact) | tier 6 routine impact (+ tier 5 modifier); coalesce per target/event tick; do not emit from every overlap/beam probe; impacts may be deferred if budget denies |
| Charge stage 1 | `charge_start` one-shot | tier 4/3 boundary cue; dedupe on rising edges only |
| Charge stage 2 | start `charge_sustain` loop under owner token | tier 4; loop voice + owner lease; idempotent start; no duplicate if already active |
| Charge stage 3 / overload-ready | `charge_threshold` one-shot (plus perhaps stage pitch) | tier 3 reward or 4 identity, pinned once; no stage-decay sound |
| Release / perfect / overheld | `release` (+ `overload` only for overload/perfect) | tier 4/3; cancel never plays release; release retires loop first |
| Reflect / perfect reflect | `reflect` (+ shared `perfect_reflect` accent for perfect) | tier 3 reward; one cue per reflected projectile; suppress duplicate generic `cancel` for reflect if source fact distinguishes; rail reflect emits same fact |
| Evolution unlock/activate | archetype `evolution` layer/variation selected by evolution index/id | tier 3 reward; once per evolution/revision; coalesce by evolution id |
| Synergy/combo activation or bounded trigger | archetype/element `synergy` layer/variation by combo signature | tier 5 modifier; once per combo/signature change; not per projectile; trigger depth ≤ runtime cap |
| Overdrive start/ready/finish | existing `drive_start`/`drive_ready` synth cues; finish profile `release`/`overload` keyed by finale archetype (all 7 mapped finales, plus explicit fallback once) | tier 3 reward; existing count pitch preserved (1.5 for >=30); no fallback retry if denied |
| Legacy/typing/music | keep 37 legacy hooks, 9 synth cues, 5 typing cues, `SfxMix` behavior, `DuckPlanner` warnings | do not steal tiers 1/2; preserve music warning hold queue and duck semantics |

- **Variation policy:** use the audio-only `_rng` (or a deterministic
  cosmetic hash of `(audio_seed, profile_signature, recipe, layer, shot_seq)`;
  reset sequence on build revision). Never use gameplay `SeededRng`/global
  RNG; never roll pitch/variation RNG on coalesced/denied requests. Fix the
  file-label convention in one contract (recommended 1-based `v1..vN`, matching
  committed assets and manifest) and use it in `AuditionPlan`/Python export;
  select only authored variations, bounded by recipe variation count.
- **Voice priority/coalescing:** register every new hook in
  `VoiceBudgetProbe.HOOK_TIERS` (required by existing test) and in
  `SfxMix` tables only where needed; map weapon layers to tiers 4 (identity),
  5 (modifier/evolution accent), 6 (impact), 7 (tail/cosmetic); keep warnings
  tier 1 and player damage tier 2 protected; cap per-build weapon layers so
  warnings/boss stingers always have headroom; coalescing key includes
  recipe+layer (and optionally build revision for loops) rather than letting
  different builds collide; use existing fade/steal (15 ms) and no new autoload.
- **Loop owner and retirement:** one `(owner_id, profile_signature/slot)`
  lease for at most one weapon loop voice at a time. `owner_id` is the charge
  instance (side or rail) or build revision; `stop(reason)` is idempotent,
  releases the budget voice/slot, marks the pool voice retired, and clears
  `_last_played` for that lease as needed without touching global warning
  seeds. Retire on: charge cancel/release, actual swap commit / active slot
  change, modal open (`prompt_open_changed(true)`), pause (`pause_toggled(true)`,
  also do not start a loop while paused), typing segment started, rear
  transition EXIT/close/rebind, run end/sector clear/player death/exit tree,
  Overdrive activation/finish if it owns the same owner. Do not resume a stale
  loop on modal/pause/typing end; require a new gameplay charge fact.
- **Music/warning preservation:** keep `boss_warning`/`boss_phase` priority 70
  and single voice; keep `MusicDirector` warning hold queue and boss loop
  behavior; fix the double-duck by making exactly one component own Music bus
  writes (recommended: keep `MusicDirector`'s tested `player_died` duck and
  remove/adjust AudioDirector's duplicate `player_die` duck; or move all ducking
  into `AudioDirector` and update the named MusicDirector tests under contract).
  New weapon layers must have priority <50 / zero duck so music is never ducked
  by routine fire; overdrive/evolution/synergy follow existing reward priority
  rules unless a named test changes it.
- **No gameplay RNG changes:** profile resolution and variation use only
  audio-owned RNG; source facts are emitted after gameplay decisions and never
  consumed by gameplay. Add a pinned-sim comparison test; do not add snapshot
  fields or version bumps for transient audio/loop/charge state.

## 6. Confirmed defects / risks to resolve (with evidence)

1. **P0 — Dead assets / false coverage:** 60/70 WAVs not loaded by runtime;
   8/12 archetypes have no audio; `ArchetypeDef.audio_recipe` values
   `archetype_*` match no recipe; `chrono_fracture` is completely unreferenced;
   4 of 7 `PewOverdrive` finales (`phase_guillotine`, `prismatic_choir`,
   `thunder_cathedral`, `singularity_driver`) fall back to synth
   `drive_finish`; `perfect_reflect` asset never loaded.
2. **P0 — Loop/retirement gap:** `charge_sustain` is authored loop but never
   loaded/looped; no owner on swap/modal/pause/typing/exit; rail charge stage
   silent; AudioDirector processes duck clock while paused; no loop stop event
   in rail `close()`/EXIT.
3. **P0 — Variation off-by-one:** `AuditionPlan.variation_for` and
   `audition_export.py` use 0-based 0..3 and build `__v0.wav`..`__v3.wav`;
   committed files are `__v1.wav`/`__v2.wav` (composer index 0/1; verified
   `mirror_engine__attack__v1.wav` hash `105c5b4dcfd4` equals composer index 0,
   `v2` hash `99ccfa1829a4` equals index 1). The dev scene silently gets null
   streams for variation 0/3 and skips them in `_trigger_event`/`_measure_mix`;
   runtime only ever loads v1.
4. **P1 — Clipping/loudness mismatch:** layer files peak at -1 dBFS with RMS
   spread up to 10.5 dB and sustain loop 8–10 dB hotter; no loudness target,
   no headroom bus limiter. Machine-rendered before package: 28/28 WAVs clipped;
   single_c0 clips 3–117 samples; charge c4 434–1,288; mods_compare 324–1,127;
   dense 21,894–42,393 clipped samples at 24 voices (peak 0 dBFS). Existing
   `test_audition_export.py` expects clipping >0, encoding the defect.
5. **P1 — Double duck bus writer:** `MusicDirector` absolute -12 dB/1 s on
   `player_died` vs `AudioDirector` `DuckPlanner` delta -9 dB for `player_die`
   stream; both write Music bus without shared base; restore race can leave
   wrong gain. Existing tests isolate each director.
6. **P1 — Test/contract lock-in:** `test_weapon_composer.py` fixes 11 recipes;
   `test_render_weapon_audio.py` asserts exactly 70 files and fixed weapons;
   `test_audition_plan.gd` fixes 4 weapons; `test_voice_budget_wiring.gd`
   requires every `_streams` key in `HOOK_TIERS`; `test_sfx_bank.gd` requires
   every `hook_names()` key to be an `.ogg` override. New layers/recipes cannot
   pass without a production/runtime lease that explicitly names the test
   contract updates (AGENTS: never edit unnamed tests).
7. **P2 — Import/doc/policy mismatch:** folder README says do not commit
   `.import`; AGENTS says commit `*.import`; 0 `.import` in weapons folder; both
   `run_tests.sh` and `export.sh` run `--import` first, so a clean CI/export
   works only because of that import pass; `docs/evolution/STATUS.md` still says
   70 WAVs "not played in game yet" despite BB-audio subset wiring; `README`
   names 4 weapons while 8 archetypes are pending.

## 7. Independent implementation / production leases

These are proposals for parent to dispatch (one writer per file, no shared
edits; parent owns EventBus/imports/UIDs/final CI/PRs). File paths not listed
remain untouched by that worker.

### Lease A — `WI-AUDIO-PROD` (offline production; Python only, no Godot/import)

**Exclusive files:**
`tools/sfx/weapon_recipes.json`, `tools/sfx/weapon_composer.py`,
`tools/sfx/render_weapon_audio.py`, `assets/audio/weapons/**` (WAVs,
`manifest.json`, `README.md`; do not commit `.import` yourself—parent generates
on integration), `tools/sfx/test_weapon_composer.py`,
`tools/sfx/test_render_weapon_audio.py`, new
`tools/sfx/test_weapon_audio_coverage.py` (name may be chosen), and
`/tmp` audition outputs only. Does not touch `src/`, `data/`, `tests/`, or
existing `tools/sfx/audition_export.py`/`test_audition_export.py` (runtime
lease owns those).

**Done contract:**
- Recipe/asset set covers all 12 archetype ids (resolve `archetype_<id>`
  alias), 6 layer elements (`bleed,burn,freeze,poison,shock,void`), all 32
  `ModifierCatalog` `audio_accent` keys via bounded alias/recipe map (explicitly
  list aliases, e.g. existing legacy names), and explicit `evolution`/`synergy`
  layers/cues plus Overdrive coverage for all 7 `PewOverdrive` finales; bounded
  variations (at least 2 for attack/impact/accent/release/charge_threshold/
  reflect; v1 loop for sustain), total size budget updated and tested.
- Loudness/headroom targets in composer/render (or per-layer gain metadata)
  replace peak-only normalization; sustain loop balanced within a stated
  tolerance of attack/body; reference single-shot and dense mixes do not clip.
- Manifest/README document exact file count, recipe/archetype/asset mapping,
  loop flag, variations, loudness targets, import policy and fresh render
  command; no orphan committed assets (or explicitly marked audition-only).
- Python checks: existing `test_render_weapon_audio.py` (3/3),
  `test_weapon_composer.py` (4/4) updated under this named lease, plus new
  named tests: `test_all_twelve_archetype_recipes_have_twelve_plus_layers`,
  `test_all_modifier_accent_keys_resolve_to_authored_accent`,
  `test_evolution_and_synergy_layers_render_deterministically`,
  `test_layer_loudness_targets_and_reference_mix_headroom`,
  `test_variation_file_labels_match_runtime_contract`,
  `test_render_manifest_has_no_orphan_or_missing_assets`.
- Re-run `python3 -B -m unittest tools/sfx/test_render_weapon_audio.py
  tools/sfx/test_weapon_composer.py tools/sfx/test_weapon_audio_coverage.py -v`;
  package `build_package.py --out /tmp/.../after` must show 12/12 archetypes,
  0 clipped WAVs; report actual outputs in progress note. Human listening
  remains separate/pending.

### Lease B — `WI-AUDIO-RUNTIME` (GDScript audio + audition tooling)

**Exclusive files:**
`src/audio/audio_director.gd`, `src/audio/sfx_mix.gd`,
`src/audio/voice_budget.gd`, `src/audio/voice_budget_probe.gd`,
`src/audio/duck_planner.gd`, new `src/audio/weapon_audio_profile.gd`,
new `src/audio/weapon_audio_loop_owner.gd` (or equivalent bounded modules),
`src/audio/audition/audition_plan.gd`, `weapon_audition.gd`,
`weapon_audition.tscn`, `tools/sfx/audition_export.py`,
`tools/sfx/test_audition_export.py`; new GUT tests
`tests/audio/test_weapon_audio_profiles.gd`,
`tests/audio/test_weapon_audio_loops.gd`,
`tests/audio/test_weapon_audio_mix.gd` (and `test_weapon_audio_audition.gd` if
split); updates to existing tests only if explicitly named here:
`tests/audio/test_audition_plan.gd` (variation/layer vocabulary),
and only if the single-writer duck fix changes MusicDirector:
`src/audio/music_director.gd`, `tests/audio/test_music_director.gd`,
`tests/audio/test_music_layers.gd` (name explicitly in dispatch if taken).
Does not touch `src/core/event_bus.gd`, `run_controller.gd`,
`weapon_system*.gd`, `weapon_rack.gd`, `combat_kit.gd`,
`src/rearview/rail_weapon*.gd`, `typing_director.gd`, `pew_overdrive.gd`, or
any `data/**`, `assets/**` file.

**Done contract:**
- Implement bounded `WeaponAudioProfile` resolution/cache per build
  signature; event mapping for fire/impact/charge/reflect/evolution/synergy/
  overdrive; namespace all layer hooks; load only authored variations with one
  fixed label convention; add `HOOK_TIERS` and `SfxMix` entries for every new
  hook; retain 37 legacy OGG hooks/9 synth cues/5 typing cues; no new autoload;
  no gameplay RNG use; preserve `VoiceBudget` 24/global, tier caps, 40 ms
  coalescing, pitch-RNG-once-on-play, protected tiers 1/2, warning precedence.
- Implement loop owner lease with idempotent start/stop/retire on swap commit,
  modal, pause, typing segment, rail EXIT/close/rebind, run end/sector
  clear/death/exit tree; no loop survives pause/modal/swap; release/cancel
  never leaks a loop voice or pool slot; rail and side share the same profile
  cue contract (consume runtime facts; do not clone mechanics).
- Fix or coordinate the MusicDirector/AudioDirector double-duck with exactly
  one Music bus writer; preserve existing `boss_warning` queue/sting and
  `DuckPlanner` semantics and existing music tests.
- Expose deterministic `play_at_time`/inspection hooks for tests; keep `play`
  behavior for existing tests; update `AuditionPlan` + Python export to match
  fixed variation labels, 12+ archetypes, 14 layers (if added) and 0-clipping
  reference mix; update `test_audition_export.py` expectation from "clipping
  expected" to profile-bounded no-clipping only under this named lease.
- Existing tests to keep passing: `test_ballet_weapon_audio.gd`,
  `test_voice_budget*.gd`, `test_audio_director*.gd`, `test_sfx_bank.gd`,
  `test_duck_planner.gd`, `test_music_*.gd`, `test_ballet_juice.gd`,
  `tests/rearview/test_rail_weapons.gd` audio trio,
  `test_charge_wiring.gd`. New named tests (at least):
  - `test_profile_resolves_once_per_build_revision_and_is_bounded`
  - `test_all_twelve_archetypes_resolve_to_authored_layers`
  - `test_modifier_family_and_element_picks_map_to_bounded_accents`
  - `test_profile_variation_uses_audio_rng_and_leaves_gameplay_rng_untouched`
  - `test_fire_impact_charge_layers_follow_bounded_event_mapping`
  - `test_charge_start_sustain_threshold_release_stages_are_distinct`
  - `test_perfect_reflect_and_reflect_cues_do_not_double_generic_cancel`
  - `test_evolution_synergy_and_overdrive_cues_fire_once_per_signature`
  - `test_loop_owner_retires_on_swap_modal_pause_typing_and_exit`
  - `test_loop_owner_release_is_idempotent_without_pool_leak`
  - `test_weapon_layers_never_steal_critical_warning_and_cap_global_24`
  - `test_coalesced_and_denied_layers_do_not_roll_pitch_or_variant_rng`
  - `test_music_warning_duck_and_death_duck_single_writer_restore`
  - `test_reference_dense_weapon_mix_has_no_clipping_headroom`
  - `test_typing_cues_and_music_queue_survive_weapon_mix`
  - `test_rail_audio_cues_match_side_profile_contract` (in new
    `tests/rearview/test_rail_weapon_audio.gd` only if leased with WI-RAIL, or
    in audio test via facts).

### Lease C — `WI-AUDIO-FACTS` (owned by WI-RUNTIME / WI-RAIL, not the audio worker)

**Shared files (require runtime-owner ticket naming EventBus):**
`src/core/event_bus.gd` (+ `ARCHITECTURE.md` if new signals),
`docs/progress/WI-RUNTIME.md`/`WI-RAIL.md` as applicable;
`src/weapons/weapon_system*.gd`, `src/weapons/weapon_rack.gd`,
`src/weapons/layers/weave_presenter.gd`, `src/combat/combat_kit.gd`,
`src/combat/pew_overdrive.gd`, `src/core/run_controller.gd`,
`src/rearview/rail_weapon*.gd`, `src/rearview/rear_view_mode.gd`,
`src/rearview/campaign_flight.gd`, `src/typing/typing_director.gd`; tests in
`tests/core`/`tests/weapons`/`tests/rearview`/`tests/typing`.

**Handoff contract (facts audio consumes; cosmetics cannot feed back):**
- `weapon_audio_build` (or equivalent semantic event) with build revision,
  active slot, archetype id(s), element/delivery/family picks, evolution ids,
  synergy/combo id + signature, emitted after actual swap commit/build change
  (side and rail same payload; may be derived from `WeaponBuild`/`FamilyComposer`
  result once per revision).
- `weapon_audio_fire` (one per trigger/volley; side & rail; weapon id,
  build revision, kind, position, option count) and `weapon_audio_impact`
  (accepted damage contact; target/context, attribution, trigger depth,
  element/essence, position) bounded per tick; not per raw collision/probe.
- `weapon_audio_charge(kind, stage, previous_stage, reason, perfect, overheld,
  weapon_id, slot, owner_token)` for stage up, release, and cancel reasons
  (`swap/modal/pause/typing/exit/weapon/autopilot/transition/close`) from both
  side `WeaponSystem` and `RailWeapons` `ChargeWiring`.
- `weapon_audio_reflect(perfect, archetype_id, position)` from side
  `CombatKit` and rail reflect/campaign flight; once per reflected projectile,
  distinguishes cancel vs reflected/perfect.
- `weapon_audio_evolution(evolution_id, archetype_id, position)` and
  `weapon_audio_synergy(synergy_id, signature, trigger_depth, position)` once
  on activation/unlock/bounded trigger (never per projectile).
- Existing `weapon_rack_changed`, `prompt_open_changed`, `pause_toggled`,
  `typing_segment_started/ended`, `run_started/ended`, `sector_*`,
  `player_died`, `overdrive_changed/finished`, `weave_changed` continue to
  provide lifecycle facts; document exact semantics in `ARCHITECTURE.md`.
- Named checks in that lease (owner to write/run):
  `test_weapon_audio_build_fact_carries_revision_and_family_signature`,
  `test_side_and_rail_audio_facts_match_same_schema`,
  `test_charge_audio_fact_emits_stage_release_and_cancel_reasons`,
  `test_reflect_and_perfect_reflect_facts_distinguish_cancel_context`,
  `test_evolution_synergy_facts_fire_once_and_respect_trigger_depth`,
  `test_audio_facts_do_not_change_gameplay_rng_or_snapshot`.
  Parent integrates the EventBus signal addition + ARCHITECTURE update.

## 8. Reproducible audition package and next steps

- Package scripts and current before outputs:
  `/tmp/opencode/wi-audio-audit/` with `README.md`, `audit_signals.py`
  (`signals.json`), `build_package.py` (`before/` has 28 WAVs +
  `manifest.json` + `reel_before.wav`), `make_reel.py`,
  `compare_packages.py`. The same `build_package.py --out .../after` is the
  reproducible after package; `compare_packages.py` prints the before/after
  summary (archetypes, 12/12 coverage, missing list, per-scenario
  played/coalesced/denied/max_voices, clipped samples). All outputs are under
  `/tmp/opencode`; nothing was written into the repo except this report and
  `docs/progress/WI-AUDIO-AUDIT.md`.
- Immediate handoff order: (1) parent/runtime owner pins Lease C facts + fixes
  double-duck ownership; (2) `WI-AUDIO-PROD` renders the 12-archetype/element/
  accent/evolution/synergy set with loudness targets and fixed variation
  labels; (3) `WI-AUDIO-RUNTIME` lands profile/loop/priority wiring against
  those assets and facts; (4) run Python tests + package diff + GUT audio/
  rail/typing/sim suites in CI; (5) a human with an audio device listens to
  `after/reel_after.wav` and representative campaign builds and records the
  result separately (**A/H remain pending until observed**).
