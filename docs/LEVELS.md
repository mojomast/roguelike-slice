# Levels

A concise reference for how levels work in this repo and for the five levels
that exist today. Everything here is read from the data files named below.

## How a level works

A level is data: `data/levels/level_<N>.tres` (`LevelDef`). `LevelLibrary`
loads every `LevelDef` in `data/levels/`, sorts by `order` (then `id`), and
`activate()` is the single place a look is applied: art set to `SkinLibrary`,
colours to `Palette`, VFX tint to `VfxBus`, clear colour to the renderer, then
`level_changed` / `skin_changed` fire.

| `LevelDef` field | Points at |
|---|---|
| `id`, `display_name`, `order` | Identity and sector position (`order` defaults to 1) |
| `stage` | `StageDef`: waves, duration, scroll speed, mid-boss, boss |
| `art` | `SkinDef` (art set): `root_dir`, `search_dirs`, key map, fit/pixel rules, fallback |
| `protagonist` | Hero art set; every level uses `data/art/protagonist_neon.tres` |
| `palette` | `LevelPalette`: background, enemy/boss/bullet/UI colours |
| `vfx_tint` | `VfxTintProfile`: colour multiplier, over-bright, glow, colour roles |
| `backgrounds` | `BackgroundLayerDef` list for the tiled `ParallaxBackdrop` |
| `boss_backgrounds` | Optional second list crossfaded in on the boss warning |
| `hud` | Optional `HudLayoutDef` (only level 1 has one) |
| `music`, `boss_music` | `MusicDef` cues in `data/music/` (boss theme is shared) |
| `track` | Optional `LevelTrackDef`; empty means tiled backgrounds |

- **Track vs tiles.** With a `track`, the level scrolls through ordered
  `SegmentDef`s instead of repeating tiles. Each segment has 2048 px width by
  default, its own layers (or the track's `default_layers`), optional terrain,
  set pieces, waves, an enter event and optional music. The last segment is the
  `boss_arena`; the scroll eases to a stop when the boss spawns. Track art paths
  are computed as `art_root/<segment id>/<layer>.png`; missing files draw
  captioned procedural placeholders. The render spec is
  `docs/art/LEVEL_TRACK_SPEC.md`.
- **Art sets.** `SkinDef` searches `search_dirs` in order and recursively, then
  `fallback`, then placeholder art. Level sets use `level1_keys` aliases so
  level 1 file names keep resolving.
- **Sector order.** `RunState.TOTAL_SECTORS` is 3, so a normal run plays three
  sectors (levels 1-3). `LevelLibrary.for_sector(n)` walks levels by `order` and
  repeats the last one when they run out; `--level=<id>` shifts the start, which
  is how levels 4 and 5 are played today.

## Level reference

| # | id | Name | Art style | Stage | Track | Mid-boss | End boss |
|---|---|---|---|---|---|---|---|
| 1 | `level_1` | Neon Reef | `neon_synthwave` | `stage_1` | `level_1_track` (8) | `gatekeeper` | `core_warden` |
| 2 | `level_2` | Iron Lattice | `hardsurface_pixel` | `stage_2` | none (tiled) | `gatekeeper` | `dreadnought` |
| 3 | `level_3` | Crimson Vein | `blood_flesh` | `stage_3` | `level_3_track` (6) | `clot_colossus` | `heart_of_the_vein` |
| 4 | `level_4` | Cel Shock | `toon_cel` | `stage_4` | `level_4_track` (8) | `gatekeeper` (copy) | `dreadnought` (copy) |
| 5 | `level_5` | Hive Forge | `biomech` | `stage_5` | `level_5_track` (8) | `gatekeeper` (copy) | `dreadnought` (copy) |

## Level 1: Neon Reef

- `data/levels/level_1.tres`; no `order` field, so the default 1 applies.
- Art `data/art/neon_synthwave.tres`: searches `assets/level1` then
  `assets/level1/extras`, key map `data/art/level1_keys.tres`, `fit_to_size`,
  fallback `data/art/neon_synthwave_audition.tres`.
- Palette `data/levels/palettes/neon_synthwave.tres`; tint
  `data/vfx/tints/neon_synthwave.tres`.
- Backgrounds: `bg_l1a_sky` (6), `bg_l1a_far` (16), `bg_l1a_mid` (34),
  `bg_l1a_near` (72), `bg_layer_front` (150, front). Boss set: `bg_l1b_sky`,
  `bg_l1b_far`, `bg_l1b_mid`, `bg_l1b_near` at the same speeds.
- HUD `data/ui/hud_neon_synthwave.tres`; music `stage_neon_synthwave`
  ("Neon Reef").
- `data/stages/stage_1.tres`: 22 waves, `duration = 46.0`, scroll 90 px/s,
  mid-boss `gatekeeper` at 23 s, boss `core_warden` ("Core Warden").
- Enemies: `dart`, `weaver`, `turret`, `spinner`, `mine`, `sniper`, `splitter`,
  `lancer`.
- Track `data/levels/tracks/level_1_track.tres`, art root
  `assets/level1/track`, 8 x 2048 px (16384 px): `s01_neon_gate` "Neon Gate",
  `s02_neon_boulevard` "Neon Boulevard", `s03_foundry_intake` "Foundry Intake",
  `s04_foundry_stacks` "Foundry Stacks", `s05_coolant_trench` "Coolant Trench",
  `s06_storm_front` "Storm Front", `s07_storm_eye` "Storm Eye",
  `s08_core_arena` "Core Arena" (boss arena). Terrain on s03-s06, segment waves
  on s03-s07.

## Level 2: Iron Lattice

- `data/levels/level_2.tres`, `order = 2`.
- Art `data/art/hardsurface_pixel.tres`: `assets/level2` then
  `assets/auditions/hardsurface_pixel`, audition key map, `fit_to_size = false`,
  `pixel_scale = 0.5`, nearest `texture_filter`.
- Palette `data/levels/palettes/hardsurface_pixel.tres`; tint
  `data/vfx/tints/hardsurface_pixel.tres` (warm/orange).
- Backgrounds: `bg_layer_0` (8), `bg_layer_1` (24), `bg_layer_2` (62). No
  `boss_backgrounds`, no HUD. Music `stage_hardsurface_pixel` ("Iron Lattice").
- No track: the tiled `ParallaxBackdrop` is used.
- `data/stages/stage_2.tres`: 30 waves, `duration = 48.0`, scroll 95 px/s,
  mid-boss `gatekeeper` at 31.5 s, boss `dreadnought` ("Dreadnought").
- Enemies: `dart`, `weaver`, `turret`, `spinner`, `carrier`, `hatch`, `walker`,
  `mine`, `sniper`, `bomber`, `shieldbearer`, `splitter`, `lancer`, `stalker`,
  `pulsar`, `swarmling`, `hornet`, `orbiter`, `sentinel`.

## Level 3: Crimson Vein

- `data/levels/level_3.tres`, `order = 3`.
- Art `data/art/blood_flesh.tres`: `root_dir = assets/level3`, searches
  `assets/level2`, fallback `neon_synthwave`.
- Palette `data/levels/palettes/blood_flesh.tres` (crimson, maroon, bone,
  bile-amber); tint `data/vfx/tints/blood_flesh.tres` (warm red, glow below
  neon) carrying the `blood`, `blood_dark` and `bile` roles. The `blood` role
  turns gore effects on.
- Backgrounds: `bg_layer_0..2` at 8/24/62; boss set uses `bg_l1b_far/mid/near`.
- Music reuses `stage_hardsurface_pixel` ("Iron Lattice"); no HUD.
- `data/stages/stage_3.tres`: 48 waves. The first 30 keep stage 2's times and
  swap in blood enemies (`swarmling` to `leech`, `spinner` to `clotter`,
  `walker` to `vein_crawler`, `turret` to `marrow_turret`, `dart` to
  `plasma_cell`); 18 extra blood waves run to 97 s. The `duration` field is
  still `48.0`; on a track `LevelTrackDef.compose_stage()` recomputes the
  duration so the boss warning lands at the arena. Scroll 95 px/s.
- Enemies: `plasma_cell`, `weaver`, `marrow_turret`, `clotter`, `carrier`,
  `hatch`, `vein_crawler`, `mine`, `sniper`, `bomber`, `shieldbearer`,
  `splitter`, `lancer`, `stalker`, `pulsar`, `leech`, `hornet`, `orbiter`,
  `sentinel`, `parasite`, `sickle_cell`, `bile_spitter`, `antibody`,
  `platelet_mine`, `tapeworm_head`, `fibrin_weaver`, `macrophage`.
- Mid-boss `clot_colossus` at 31.5 s; end boss `heart_of_the_vein`.
- Track `data/levels/tracks/level_3_track.tres`, art root
  `assets/level3/track`, 6 x 2048 px (12288 px): `s01_vein_gate` "Vein Gate",
  `s02_artery_tunnel` "Artery Tunnel", `s03_heart_chamber` "Heart Chamber",
  `s04_marrow_falls` "Marrow Falls", `s05_clot_fields` "Clot Fields",
  `s06_womb_arena` "Womb Arena" (boss arena). Visual only: no waves, no
  terrain.

## Level 4: Cel Shock

- `data/levels/level_4.tres`, `order = 4`.
- Art `data/art/toon_cel.tres`: `root_dir = assets/level4`, searches
  `assets/level3`, `assets/level2`, `assets/auditions/toon_cel`, fallback
  `neon_synthwave`.
- Palette `data/levels/palettes/toon_cel.tres`; tint
  `data/vfx/tints/toon_cel.tres` with the `ink`, `halftone` and `pop` roles and
  low glow. It has no `blood` role, so gore stays off.
- Backgrounds: `bg_layer_0..2` at 8/24/62. No HUD. Music `stage_toon_cel`
  ("Ink & Bounce").
- `data/stages/stage_4.tres`: a copy of stage 2's 30 waves and layer values
  with `duration = 180.0`, scroll 95 px/s. Mid-boss `gatekeeper` at 31.5 s,
  end boss `dreadnought`. Those two and the enemy set are placeholders; the
  toon HOOK ticket owns replacing them.
- Enemies (still stage 2's): `dart`, `weaver`, `turret`, `spinner`, `carrier`,
  `hatch`, `walker`, `mine`, `sniper`, `bomber`, `shieldbearer`, `splitter`,
  `lancer`, `stalker`, `pulsar`, `swarmling`, `hornet`, `orbiter`, `sentinel`.
- Not wired in yet: the toon enemies `rubber_drone`, `ink_blot`, `windup_toy`,
  `paint_can`, `comic_bubble`, `balloon_bomber` (and the other toon enemies
  under `data/enemies/`) and the toon bosses `windup_giant` (mid) and
  `ink_tyrant` (end). They exist as data and tests only and are not referenced
  by `stage_4`.
- Track `data/levels/tracks/level_4_track.tres`, art root
  `assets/level4/track`, 8 x 2048 px (16384 px), each segment listing
  `sky`/`far`/`mid`/`near`: `s01_ink_gate` "Ink Gate", `s02_cel_boulevard`
  "Cel Boulevard", `s03_comic_city` "Comic City", `s04_candy_chasm`
  "Candy Chasm", `s05_balloon_sky` "Balloon Sky", `s06_paint_factory`
  "Paint Factory", `s07_pop_canyon` "Pop Canyon", `s08_toon_arena` "Toon Arena"
  (boss arena). Visual only: no waves, no terrain.

## Level 5: Hive Forge

- `data/levels/level_5.tres`, `order = 5`.
- Art `data/art/biomech.tres`: `root_dir = assets/level5`, searches
  `assets/level4`, `assets/level3`, `assets/level2`, fallback `neon_synthwave`.
- Palette `data/levels/palettes/biomech.tres`; tint
  `data/vfx/tints/biomech.tres` (green-amber) with the `bile`, `explosion` and
  `steam` roles and no `blood` role.
- Backgrounds: `bg_layer_0..2` at 8/24/62. No HUD. Music `stage_biomech`
  ("Marrow Engine").
- `data/stages/stage_5.tres`: a copy of stage 2's 30 waves and layer values
  with `duration = 180.0`, scroll 95 px/s. Mid-boss `gatekeeper` at 31.5 s,
  end boss `dreadnought`. Those are placeholders for the biomech HOOK ticket.
- Enemies (still stage 2's): the same 19 ids as level 4.
- Not wired in yet: the biomech enemies `piston_crawler`, `sinew_whip`,
  `chrome_wasp`, `nerve_spitter`, `bone_turret`, `forge_drone` (and the other
  biomech enemies under `data/enemies/`) and the biomech bosses `hive_guardian`
  (mid) and `forge_core` (end). They exist as data and tests only and are not
  referenced by `stage_5`.
- Track `data/levels/tracks/level_5_track.tres`, art root
  `assets/level5/track`, 8 x 2048 px (16384 px) using the four
  `default_layers`: `s01_bone_gate` "Bone Gate", `s02_sinew_corridor`
  "Sinew Corridor", `s03_piston_heart` "Piston Heart", `s04_coolant_veins`
  "Coolant Veins", `s05_hive_forge` "Hive Forge", `s06_neural_spire`
  "Neural Spire", `s07_chrome_gullet` "Chrome Gullet", `s08_core_arena`
  "Core Arena" (boss arena). Visual only: no waves, no terrain.

## How to add a level

Drawn from how levels 3, 4 and 5 were built. Data only; no code edits.

1. **LevelDef.** Add `data/levels/level_<N>.tres` with a unique `id`, a
   `display_name`, `order = N`, and references to the stage, art set,
   `protagonist = data/art/protagonist_neon.tres`, palette, VFX tint, at least
   three tiled `backgrounds`, a `music` cue, and the track. `LevelLibrary`
   discovers it automatically; no registry edit.
2. **Art keys.** Add `data/art/<style>.tres` (`SkinDef`): `root_dir =
   res://assets/level<N>`, `search_dirs` with a fallback chain through the
   earlier level folders, `key_map = data/art/level1_keys.tres`,
   `fit_to_size = true` (or `pixel_scale` for pixel art), `anim_fps`, and a
   `fallback` set so every key resolves before the real art lands.
3. **Palette and tint.** Add `data/levels/palettes/<style>.tres`
   (`LevelPalette`) and `data/vfx/tints/<style>.tres` (`VfxTintProfile`). Give
   the tint only the colour roles the level actually uses (level 3 enables
   `blood`; levels 4 and 5 deliberately do not).
4. **Track.** Add `data/levels/tracks/level_<N>_track.tres` (`LevelTrackDef`):
   an `art_root` under `assets/level<N>/track`, four `default_layers` (sky LOOP
   0.1, far, mid, near), and fixed-id segments of 2048 px. New levels start
   visual only (no waves, no terrain) and finish with one `boss_arena = true`
   last segment. Level 3 used 6 segments; levels 4 and 5 used 8.
5. **Stage.** Add `data/stages/stage_<N>.tres` (`StageDef`) whose waves start as
   a copy of `stage_2` (or an earlier stage) so seeded autopilot runs keep
   winning; set `scroll_speed`, `layer_speeds`, `layer_tints`, a mid-boss or
   none, and the end boss. Levels 4 and 5 set `duration = 180.0`; level 3 kept
   48.0 and added waves later.
6. **Enemies and bosses.** New enemies are `EnemyDef` in `data/enemies/`, new
   bosses are `BossDef` in `data/bosses/` (data only, with patterns). A
   separate hook ticket wires them into the stage's waves, `mid_boss` /
   `mid_boss_time` and `boss`, because that is what changes autopilot outcomes.
7. **ASSET_CONTRACT rows.** Every `EnemyDef` and `BossDef` in `data/` names a
   `sprite_key`, and `tests/skins/test_asset_contract.gd` checks every one of
   those keys (wired into a stage or not) against `docs/ASSET_CONTRACT.md`.
   Add a row, or reuse an already documented key, whenever a new def
   introduces a key. Levels 3-5 reuse `level1_keys`, the earlier art sets and
   existing enemy/boss keys, so they needed no new rows for the placeholder
   phase. Track art is governed by `docs/art/LEVEL_TRACK_SPEC.md` instead of
   the contract table.
8. **Tests and run.** Add `tests/levels/test_level_<N>.gd` with the named
   contract tests (validates, keeps the neon protagonist, track has the
   expected segments and ids, stage waves name known enemies; level 3 also
   checked order and the tint role). Run
   `tools/run_tests.sh -gselect=test_level_<N>.gd`, then the whole suite, and
   film it with `film.bat -Autoplay -Seed 7 -Level level_<N>`.
