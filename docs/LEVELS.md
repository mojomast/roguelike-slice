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
| `art` | `SkinDef` (art set): folders, key map, fit/pixel rules, fallback |
| `protagonist` | Hero art set; every level uses `data/art/protagonist_neon.tres` |
| `palette` | `LevelPalette`: background, enemy/boss/bullet/UI colours |
| `vfx_tint` | `VfxTintProfile`: colour multiplier, over-bright, glow, colour roles |
| `backgrounds` | `BackgroundLayerDef` list for the tiled `ParallaxBackdrop` |
| `boss_backgrounds` | Optional second list crossfaded in on the boss warning |
| `hud` | Optional `HudLayoutDef` (only level 1 has one) |
| `music`, `boss_music` | `MusicDef` cues in `data/music/` (boss theme is shared) |
| `track` | Optional `LevelTrackDef`; empty means tiled backgrounds |

- **Track vs tiles.** With a `track`, the level scrolls through ordered
  `SegmentDef`s (2048 px by default) instead of repeating tiles. Each segment
  has layers, optional terrain, set pieces, waves, an enter event and optional
  music; the last is the `boss_arena`, where the scroll eases to a stop. Track
  art is `art_root/<segment id>/<layer>.png`; missing files draw captioned
  placeholders. Levels 1, 3, 4 and 5 ship full track art. Spec:
  `docs/art/LEVEL_TRACK_SPEC.md`.
- **Art sets.** `SkinDef` searches `root_dir` and `search_dirs` recursively,
  then `fallback`, then placeholder art. Level 1 and levels 3-5 use the
  `level1_keys` aliases; level 2 uses the audition key map. Every level 4/5
  enemy def still borrows an earlier-level key (see below).
- **Sector order.** `RunState.TOTAL_SECTORS` is 3, so a normal run plays levels
  1-3. `for_sector(n)` walks by `order` and repeats the last level; `--level=`
  shifts the start, so `--level=level_4` plays 4, 5, then 5.

## Level reference

| # | id | Name | Art style | Stage | Track | Mid-boss (time) | End boss |
|---|---|---|---|---|---|---|---|
| 1 | `level_1` | Neon Reef | `neon_synthwave` | `stage_1` | `level_1_track` (8) | `gatekeeper` (23.0 s) | `core_warden` |
| 2 | `level_2` | Iron Lattice | `hardsurface_pixel` | `stage_2` | none (tiled) | `gatekeeper` (31.5 s) | `dreadnought` |
| 3 | `level_3` | Crimson Vein | `blood_flesh` | `stage_3` | `level_3_track` (6) | `clot_colossus` (31.5 s) | `heart_of_the_vein` |
| 4 | `level_4` | Cel Shock | `toon_cel` | `stage_4` | `level_4_track` (8) | `windup_giant` (80.0 s) | `ink_tyrant` |
| 5 | `level_5` | Hive Forge | `biomech` | `stage_5` | `level_5_track` (8) | `hive_guardian` (82.0 s) | `forge_core` |

All stages use a 2.5 s boss warning. Levels 2-5 scroll at 95 px/s; level 1
keeps the `StageDef` default of 90 px/s.

## Level 1: Neon Reef

- `data/levels/level_1.tres`; no `order` field, so the default 1 applies.
- Art `data/art/neon_synthwave.tres`: searches `assets/level1` then
  `assets/level1/extras`, key map `data/art/level1_keys.tres`, `fit_to_size`,
  10 fps, per-key scales, fallback `data/art/neon_synthwave_audition.tres`.
  Palette `neon_synthwave`; tint `data/vfx/tints/neon_synthwave.tres`.
- Backgrounds: `bg_l1a_sky` (6), `bg_l1a_far` (16), `bg_l1a_mid` (34),
  `bg_l1a_near` (72), `bg_layer_front` (150, front). Boss set: `bg_l1b_sky`,
  `bg_l1b_far`, `bg_l1b_mid`, `bg_l1b_near` at the same speeds plus the front
  layer. HUD `data/ui/hud_neon_synthwave.tres`; music `stage_neon_synthwave`
  ("Neon Reef", 140 bpm).
- `data/stages/stage_1.tres`: 22 waves from 1.5 s to 44.0 s, `duration = 46.0`,
  scroll 90 px/s (default), layer speeds 6/22/60/170, mid-boss `gatekeeper`
  at 23.0 s, boss `core_warden` ("Core Warden").
- Enemies: `dart`, `weaver`, `turret`, `spinner`, `mine`, `sniper`, `splitter`,
  `lancer`.
- Track `data/levels/tracks/level_1_track.tres`, art root
  `assets/level1/track`, 8 x 2048 px (16384 px): `s01_neon_gate` "Neon Gate",
  `s02_neon_boulevard` "Neon Boulevard", `s03_foundry_intake` "Foundry Intake",
  `s04_foundry_stacks` "Foundry Stacks", `s05_coolant_trench` "Coolant Trench",
  `s06_storm_front` "Storm Front", `s07_storm_eye` "Storm Eye",
  `s08_core_arena` "Core Arena" (boss arena). Terrain on s03-s06, segment waves
  on s03-s07. Art folders: `assets/level1/` with `_shared`, `backgrounds`,
  `bosses`, `enemies`, `extras`, `fx`, `pickups`, `player`, `projectiles`,
  `track` and the four `ui_*` folders.

## Level 2: Iron Lattice

- `data/levels/level_2.tres`, `order = 2`.
- Art `data/art/hardsurface_pixel.tres`: `assets/level2` then
  `assets/auditions/hardsurface_pixel`, audition key map, `fit_to_size = false`,
  `pixel_scale = 0.5`, nearest `texture_filter`, 12 fps, no `root_dir`.
  Palette `hardsurface_pixel`; tint `data/vfx/tints/hardsurface_pixel.tres`
  (warm orange).
- Backgrounds: `bg_layer_0` (8), `bg_layer_1` (24), `bg_layer_2` (62). No
  `boss_backgrounds`, no HUD. Music `stage_hardsurface_pixel` ("Iron Lattice",
  150 bpm). No track: the tiled `ParallaxBackdrop` is used. `assets/level2/` is
  a flat set of sprite PNGs, contact sheets and `build*.py` generators.
- `data/stages/stage_2.tres`: 30 waves from 1.5 s to 47.7 s,
  `duration = 48.0`, scroll 95 px/s, layer speeds 8/24/62/160,
  mid-boss `gatekeeper` at 31.5 s, boss `dreadnought` ("Dreadnought").
- Enemies: `dart`, `weaver`, `walker`, `carrier`, `hatch`, `spinner`, `turret`,
  `mine`, `sniper`, `bomber`, `shieldbearer`, `splitter`, `lancer`, `stalker`,
  `pulsar`, `swarmling`, `hornet`, `orbiter`, `sentinel`.

## Level 3: Crimson Vein

- `data/levels/level_3.tres`, `order = 3`.
- Art `data/art/blood_flesh.tres`: `root_dir = assets/level3`, searches
  `assets/level2`, fallback `neon_synthwave`, key map `level1_keys`,
  `fit_to_size`, 12 fps. Palette `blood_flesh` (crimson, maroon, bone,
  bile-amber); tint `data/vfx/tints/blood_flesh.tres` (warm red, glow below
  neon) carrying the `blood`, `blood_dark` and `bile` roles. The `blood` role
  turns gore effects on.
- Backgrounds: `bg_layer_0..2` at 8/24/62. `boss_backgrounds` names
  `bg_l1b_far`, `bg_l1b_mid` and `bg_l1b_near`; the aliases resolve them to
  `assets/level3/boss_bg/{far,mid,near}.png` at 6/22/54 px/s. Music reuses
  `stage_hardsurface_pixel` ("Iron Lattice"); no HUD.
- `data/stages/stage_3.tres`: 48 waves. The first 30 keep stage 2's times; ten
  of them swap the enemy (`dart` to `plasma_cell`, `walker` to `vein_crawler`,
  `spinner` to `clotter`, `turret` to `marrow_turret`, `swarmling` to `leech`).
  Eighteen extra blood waves run from 55 s to 97 s. The raw `duration` field is
  still `48.0`; on a track `LevelTrackDef.compose_stage()` recomputes the
  duration so the boss warning lands at the arena. Scroll 95 px/s.
- Enemies: `plasma_cell`, `weaver`, `vein_crawler`, `carrier`, `hatch`,
  `clotter`, `marrow_turret`, `mine`, `sniper`, `bomber`, `shieldbearer`,
  `splitter`, `lancer`, `stalker`, `pulsar`, `leech`, `hornet`, `orbiter`,
  `sentinel`, `parasite`, `sickle_cell`, `bile_spitter`, `antibody`,
  `platelet_mine`, `tapeworm_head`, `fibrin_weaver`, `macrophage`.
- Mid-boss `clot_colossus` at 31.5 s; end boss `heart_of_the_vein`
  ("Heart of the Vein").
- Track `data/levels/tracks/level_3_track.tres`, art root
  `assets/level3/track`, 6 x 2048 px (12288 px): `s01_vein_gate` "Vein Gate",
  `s02_artery_tunnel` "Artery Tunnel", `s03_heart_chamber` "Heart Chamber",
  `s04_marrow_falls` "Marrow Falls", `s05_clot_fields` "Clot Fields",
  `s06_womb_arena` "Womb Arena" (boss arena); visual only, no waves or terrain.
  `assets/level3/` holds the enemy/boss/bullet/pickup PNGs plus `boss_bg/`,
  `gore/`, `setpieces/` and `track/`.

## Level 4: Cel Shock

- `data/levels/level_4.tres`, `order = 4`.
- Art `data/art/toon_cel.tres`: `root_dir = assets/level4`, searches
  `assets/level3`, `assets/level2`, `assets/auditions/toon_cel`, fallback
  `neon_synthwave`, key map `level1_keys`, `fit_to_size`, 12 fps. Palette
  `toon_cel`; tint `data/vfx/tints/toon_cel.tres` with the `ink`, `halftone`
  and `pop` roles, over-bright 1.12 and glow below neon (intensity 0.9,
  strength 0.95). It has no `blood` role, so gore stays off.
- Backgrounds: `bg_layer_0..2` at 8/24/62 as the no-track fallback. No
  `boss_backgrounds`, no HUD. Music `stage_toon_cel` ("Ink & Bounce", 156 bpm).
- `data/stages/stage_4.tres`: 54 waves from 1.5 s to 145.0 s,
  `duration = 180.0`, scroll 95 px/s, layer speeds 8/24/62/160. The first 30
  entries are stage 2's waves at their original times; 24 toon waves run from
  55 s to 145 s. Mid-boss `windup_giant` at 80.0 s, end boss `ink_tyrant`
  ("Ink Tyrant"), warning 2.5 s. On the track the composed warning moves to the
  arena approach.
- Wired enemies: the 19 stage 2 ids plus the nine toon enemies `rubber_drone`,
  `ink_blot`, `windup_toy`, `paint_can`, `comic_bubble`, `balloon_bomber`,
  `jelly_blob`, `crayon_sprinter` and `stamp_press`.
- Track `data/levels/tracks/level_4_track.tres`, art root
  `assets/level4/track`, 8 x 2048 px (16384 px), each segment listing
  `sky`/`far`/`mid`/`near`: `s01_ink_gate` "Ink Gate", `s02_cel_boulevard`
  "Cel Boulevard", `s03_comic_city` "Comic City", `s04_candy_chasm`
  "Candy Chasm", `s05_balloon_sky` "Balloon Sky", `s06_paint_factory`
  "Paint Factory", `s07_pop_canyon` "Pop Canyon", `s08_toon_arena` "Toon Arena"
  (boss arena). Visual only: no waves, no terrain.
- Art folders: `assets/level4/` holds the enemy/boss/bullet/pickup PNGs,
  `boss_bg/` and `track/` (four `_build_*` folders plus eight segment folders
  of `sky`/`far`/`mid`/`near`). Real art: the full track, the
  `boss_windup_giant` and `boss_ink_tyrant` hulls, the five `bullet_enemy_*`
  PNGs and the capsule/medal/bomb pickups. The bespoke `enemy_*.png` files are
  not referenced by the defs, and `level_4.tres` has no `boss_backgrounds` list
  for the rendered `boss_bg` layers.

## Level 5: Hive Forge

- `data/levels/level_5.tres`, `order = 5`.
- Art `data/art/biomech.tres`: `root_dir = assets/level5`, searches
  `assets/level4`, `assets/level3`, `assets/level2`, fallback `neon_synthwave`,
  key map `level1_keys`, `fit_to_size`, 12 fps, no audition search dir.
  Palette `biomech`; tint `data/vfx/tints/biomech.tres` (green-amber
  `Color(0.82, 1.08, 0.68, 1)`) with the `bile`, `explosion` and `steam` roles
  and no `blood` role.
- Backgrounds: `bg_layer_0..2` at 8/24/62 as the no-track fallback. No
  `boss_backgrounds`, no HUD. Music `stage_biomech` ("Marrow Engine", 96 bpm).
- `data/stages/stage_5.tres`: 64 waves from 0.8 s to 139.6 s,
  `duration = 180.0`, scroll 95 px/s, layer speeds 8/24/62/160. It keeps every
  stage 2 enemy/time pair and adds 34 biomech waves around them. Mid-boss
  `hive_guardian` at 82.0 s, end boss `forge_core` ("Forge Core"), warning
  2.5 s (default). On the track the composed warning moves to the arena
  approach.
- Wired enemies: the 19 stage 2 ids plus the nine biomech enemies
  `piston_crawler`, `sinew_whip`, `chrome_wasp`, `nerve_spitter`,
  `bone_turret`, `forge_drone`, `coolant_leech`, `rivet_mine` and
  `gear_grinder`.
- Track `data/levels/tracks/level_5_track.tres`, art root
  `assets/level5/track`, 8 x 2048 px (16384 px) using the four
  `default_layers`: `s01_bone_gate` "Bone Gate", `s02_sinew_corridor`
  "Sinew Corridor", `s03_piston_heart` "Piston Heart", `s04_coolant_veins`
  "Coolant Veins", `s05_hive_forge` "Hive Forge", `s06_neural_spire`
  "Neural Spire", `s07_chrome_gullet` "Chrome Gullet", `s08_core_arena`
  "Core Arena" (boss arena). Visual only: no waves, no terrain.
- Art folders: `assets/level5/` holds the enemy/boss/bullet/pickup PNGs,
  `boss_bg/` and `track/` (four `_build_*` folders plus eight segment folders).
  Real art: the full track, the `boss_hive_guardian` and `boss_forge_core`
  hulls, the five `bullet_enemy_*` PNGs and the capsule/medal/bomb pickups. The
  bespoke `enemy_*.png` files are not referenced by the defs, and
  `level_5.tres` has no `boss_backgrounds` list for the rendered `boss_bg`
  layers.

## Defined but not in a stage

These exist as `EnemyDef`/`BossDef` data and tests, but no `StageDef` wave, `mid_boss` or `boss` field references them.

- **Level 4 extras (6):** `eraser_block`, `glue_gunner`, `origami_crane`,
  `pencil_dart`, `scribble_wisp`, `sticker_swarm`. **Level 5 extras (6):**
  `cable_snake`, `hive_cell`, `marrow_pump`, `slag_spitter`, `steam_vent`,
  `synapse_node`. **Blood extras (8):** `basophil`, `dendritic_cell`,
  `eosinophil`, `lymph_node`, `mast_cell`, `neutrophil`, `prion`, `thrombus`.
  **Other:** enemies `brood_pod`, `scatterling`, `sower`; bosses `aneurysm`,
  `hive_mother`, `leech_queen`, `overseer`, `plaque_titan`, `seraph_engine`,
  `twin_lattice`.

## Placeholder sprite keys

- **`core_sprite_key`.** Every `BossDef` except `overseer` uses `boss_core_warden_core` (the Core Warden's weak point); `overseer` uses
  `boss_overseer_core`. The level 4/5 hull keys are real: `boss_windup_giant`, `boss_ink_tyrant`, `boss_hive_guardian`, `boss_forge_core`.
- **Level 4 defs** use `key used` -> `intended key`: `rubber_drone`->`enemy_swarmling` (`enemy_rubber_drone`), `ink_blot`->`enemy_clotter`
  (`enemy_ink_blot`), `windup_toy`->`enemy_dart` (`enemy_windup_toy`), `paint_can`->`enemy_turret` (`enemy_paint_can`),
  `comic_bubble`->`enemy_clotter` (`enemy_comic_bubble`), `balloon_bomber`->`enemy_bomber` (`enemy_balloon_bomber`), `jelly_blob`->`enemy_clotter`
  (`enemy_jelly_blob`), `crayon_sprinter`->`enemy_lancer` (`enemy_crayon_sprinter`), `stamp_press`->`enemy_turret` (`enemy_stamp_press`),
  `pencil_dart`->`enemy_dart` (`enemy_pencil_dart`), `sticker_swarm`->`enemy_swarmling` (`enemy_sticker_swarm`), `eraser_block`->`enemy_marrow_turret`
  (`enemy_eraser_block`), `glue_gunner`->`enemy_clotter` (`enemy_glue_gunner`), `scribble_wisp`->`enemy_plasma_cell` (`enemy_scribble_wisp`),
  `origami_crane`->`enemy_weaver` (`enemy_origami_crane`).
- **Level 5 defs** use `key used` -> `intended key`: `piston_crawler`->`enemy_vein_crawler` (`enemy_piston_crawler`), `sinew_whip`->`enemy_weaver`
  (`enemy_sinew_whip`), `chrome_wasp`->`enemy_hornet` (`enemy_chrome_wasp`), `nerve_spitter`->`enemy_stalker` (`enemy_nerve_spitter`),
  `bone_turret`->`enemy_marrow_turret` (`enemy_bone_turret`), `forge_drone`->`enemy_swarmling` (`enemy_forge_drone`), `coolant_leech`->`enemy_leech`
  (`enemy_coolant_leech`), `rivet_mine`->`enemy_mine` (`enemy_rivet_mine`), `gear_grinder`->`enemy_gunship` (`enemy_gear_grinder`),
  `steam_vent`->`enemy_turret` (`enemy_steam_vent`), `cable_snake`->`enemy_weaver` (`enemy_cable_snake`), `hive_cell`->`enemy_brood_pod`
  (`enemy_hive_cell`), `marrow_pump`->`enemy_marrow_turret` (`enemy_marrow_pump`), `slag_spitter`->`enemy_vein_crawler` (`enemy_slag_spitter`),
  `synapse_node`->`enemy_orbiter` (`enemy_synapse_node`).
- **Unwired bosses** also borrow hulls: `twin_lattice` uses `boss_core_warden`, `leech_queen` uses `boss_hive_mother`, and `plaque_titan` and
  `aneurysm` use `boss_clot_colossus` even though `boss_plaque_titan.png` and `boss_aneurysm.png` exist; `boss_aneurysm` is not in
  `docs/ASSET_CONTRACT.md`.

## How to add a level

Drawn from how levels 1-5 were built. Data only; no code edits.

1. **Level, art and tint.** Add `data/levels/level_<N>.tres` with a unique `id`,
   `display_name`, `order = N`, the stage, art set,
   `protagonist = data/art/protagonist_neon.tres`, palette, VFX tint, at least
   three tiled `backgrounds`, `music` and the track. Add
   `data/art/<style>.tres` (`SkinDef`) rooted at `assets/level<N>` with a
   `search_dirs` chain through earlier levels, `key_map =
   data/art/level1_keys.tres`, `fit_to_size` (or `pixel_scale`) and a
   `fallback`. Add the palette and tint; give the tint only the roles the level
   uses (level 3 enables `blood`; levels 4 and 5 do not).
2. **Track.** Add `data/levels/tracks/level_<N>_track.tres` (`LevelTrackDef`):
   an `art_root` under `assets/level<N>/track`, four `default_layers` (sky LOOP
   0.1, far 0.25, mid 0.5, near 0.75), and fixed-id 2048 px segments. New
   levels start visual only and finish with one `boss_arena = true` segment.
   Level 3 used 6 segments; levels 1, 4 and 5 used 8.
3. **Stage.** Add `data/stages/stage_<N>.tres` (`StageDef`) with waves,
   `duration`, `scroll_speed`, `layer_speeds`, `layer_tints`, a mid-boss and
   time or none, and the end boss. Starting from an earlier stage's waves keeps
   seeded autopilot runs winning; the hook ticket then layers its own waves
   around them. Levels 4 and 5 use `duration = 180.0`; level 3 kept 48.0.
4. **Enemies, bosses and contract rows.** New enemies are `EnemyDef` in
   `data/enemies/`, new bosses `BossDef` in `data/bosses/` (data only, with
   patterns); a separate hook ticket wires them into the stage. Every
   `EnemyDef.sprite_key`, `BossDef.sprite_key` and `BossDef.core_sprite_key`
   must be documented in `docs/ASSET_CONTRACT.md`, because
   `tests/skins/test_asset_contract.gd` checks keys from every def, wired or
   not. Level 4/5 added hull rows for `boss_windup_giant`, `boss_ink_tyrant`,
   `boss_hive_guardian` and `boss_forge_core`; their enemy defs still reuse
   documented earlier-level keys. Track art is governed by
   `docs/art/LEVEL_TRACK_SPEC.md` instead of the contract table.
5. **Tests and run.** Add `tests/levels/test_level_<N>.gd` with the named
   contract tests (validates, keeps the neon protagonist, track segments and
   ids, stage waves name known enemies; level 3 also checks order and the tint
   role). Run `tools/run_tests.sh -gselect=test_level_<N>.gd`, then the whole
   suite, and film with `film.bat -Autoplay -Seed 7 -Level level_<N>`.
