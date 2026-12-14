# Levels

A concise reference for how levels work in this repo and for the five levels
that exist today. Everything here is read from the code, data and art files
named below.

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
| `music`, `boss_music` | `MusicDef` cues in `data/music/`; each level has its own stage and boss cue |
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
  `level1_keys` aliases; level 2 uses the audition key map. Level 4 and 5
  enemy defs name their own `enemy_<id>` keys; several level 3 blood enemies
  still borrow earlier keys (see "Borrowed sprite keys").
- **Sector order.** `RunState.TOTAL_SECTORS` is 5, so a normal run plays levels
  1-5. `for_sector(n)` walks by `order` and repeats the last level; `--level=`
  shifts the start, so `--level=level_4` plays 4, then 5 for the rest of the run.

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

## Shared art for levels 2-5

### Hit VFX strips

Each of `assets/level2` to `assets/level5` ships its own six flipbook strips
(beside `build_vfx.py` and `vfx_contact.png`). The same keys resolve from the
level's art root, so each level draws its own explosions, sparks and muzzle
flash; the level's `VfxTintProfile` grades them. All four levels use these
sizes:

| Key | Frames | Frame | Strip | `VfxDef` users |
|---|---|---|---|---|
| `impact_spark` | 4 | 32x32 | 128x32 | `hit_spark`, `armor_spark` |
| `explosion_small` | 8 | 64x64 | 512x64 | `explode_small`, `explode_missile` |
| `explosion_large` | 10 | 128x128 | 1280x128 | `explode_medium`, `explode_boss`, `player_death` |
| `muzzle_flash` | 3 | 32x32 | 96x32 | `muzzle_shot` |
| `shockwave_ring` | 6 | 128x128 | 768x128 | `boss_phase`, `explode_boss` |
| `smoke_puff` | 6 | 64x64 | 384x64 | none (no flipbook references the key) |

- **Level-specific look.** `assets/level2/build_vfx.py` renders hard-surface
  pixel debris, `assets/level3/build_vfx.py` blood/flesh,
  `assets/level4/build_vfx.py` ink-outlined toon and
  `assets/level5/build_vfx.py` biomech chrome/bone/amber. The checksums differ
  per level.
- **`hit_flash`.** Capsule collect and shield hits use the single-frame
  `hit_flash` key, not one of the six strips. Levels 3-5 resolve it through
  their fallback to `assets/level1/fx/hit_flash.png`; level 2 has neither the
  file nor a fallback (see "Open items").
- **Level 3 gore.** Only `data/vfx/tints/blood_flesh.tres` carries the `blood`
  and `blood_dark` roles, so gore runs on level 3 only. Its decals/drips/gibs/
  splats/vignette art lives in `assets/level3/gore/` (`docs/GORE.md`).

### Boss phase poses and core sprites

Every boss a stage 2-5 wave reaches has a multi-pose hull strip and a core
sprite. Both key maps hold one frame per pose (`loop_frames = 1`):
`level1_keys` for levels 1 and 3-5, `audition_keys` for level 2's
`boss_gatekeeper` and `boss_dreadnought`.

| Level | Boss | Hull strip (poses x frame) | Pose names | Core sprite |
|---|---|---|---|---|
| 2 | `gatekeeper` (mid) | 3 x 384x256 | Lock, Sweep, Overdrive | `boss_gatekeeper_core` (unresolved) |
| 2 | `dreadnought` (end) | 3 x 512x256 | Broadside, Flak, Finale | `boss_dreadnought_core` (unresolved) |
| 3 | `clot_colossus` (mid) | 2 x 256x224 | Spray, Globs | `boss_clot_colossus_core` (6 x 53x53, via fallback) |
| 3 | `heart_of_the_vein` (end) | 3 x 352x320 | Pulse, Arteries, Bleed-out | `boss_heart_of_the_vein_core` (6 x 53x53, via fallback) |
| 4 | `windup_giant` (mid) | 2 x 280x250 | Windup, Overdrive | `boss_windup_giant_core` (6 x 53x53) |
| 4 | `ink_tyrant` (end) | 3 x 360x320 | Ink Wash, Brush Burst, Overpaint | `boss_ink_tyrant_core` (6 x 53x53) |
| 5 | `hive_guardian` (mid) | 2 x 280x250 | Hive Volley, Overdrive | `boss_hive_guardian_core` (6 x 53x53) |
| 5 | `forge_core` (end) | 3 x 360x320 | Furnace, Pistons, Overheat | `boss_forge_core_core` (6 x 53x53) |

- **Level 2 poses resolve.** `data/art/audition_keys.tres` lists
  `boss_gatekeeper` and `boss_dreadnought` at 3 frames with `loop_frames = 1`,
  matching `level1_keys`, so each three-pose strip draws one frame per phase
  (covered by `tests/skins/test_level2_boss_poses.gd`).
- **Cores.** The level 2 and 3 bosses name their own core keys. Level 2's
  `boss_gatekeeper_core` and `boss_dreadnought_core` have no PNG under
  `assets/level2` and the art set has no fallback, so both draw placeholders.
  Level 3 resolves `boss_clot_colossus_core` and
  `boss_heart_of_the_vein_core` through the `neon_synthwave` fallback to
  six-frame 318x53 strips in `assets/level1/extras`. The four level 4/5 cores
  are their own 318x53 six-frame pulse strips.
- **Unwired pose strips.** The level 2 builder also makes pose strips for
  `overseer`, `seraph_engine` and `hive_mother`; the level 3 builder does the
  same for `leech_queen`, `plaque_titan` and `aneurysm`. No stage uses them.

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
  on s03-s07. Art folders: `assets/level1/` with `_shared`, `ambient`,
  `backgrounds`, `boss_bg`, `bosses`, `enemies`, `extras`, `fx`, `pickups`,
  `player`, `projectiles`, `track` and the four `ui_*` folders.

## Level 2: Iron Lattice

- `data/levels/level_2.tres`, `order = 2`.
- Art `data/art/hardsurface_pixel.tres`: `assets/level2` then
  `assets/auditions/hardsurface_pixel`, audition key map, `fit_to_size = false`,
  `pixel_scale = 0.5`, nearest `texture_filter`, 12 fps, no `root_dir` and no
  `fallback`. Palette `hardsurface_pixel`; tint
  `data/vfx/tints/hardsurface_pixel.tres` (warm orange, `explosion` role only).
- Backgrounds: `bg_layer_0` (8), `bg_layer_1` (24), `bg_layer_2` (62), which
  resolve through `audition_keys` to the audition `bg_layer_{far,mid,near}.png`
  art; the bespoke `bg_l2a_*` layers in `assets/level2/backgrounds/` are not
  wired. `boss_backgrounds` names `bg_l2b_far`/`bg_l2b_mid`/`bg_l2b_near` at
  6/22/54, but those keys are absent from `audition_keys`; the bespoke
  `assets/level2/boss_bg/{far,mid,near}.png` files exist but no `bg_l2b_*.png`
  does, so the boss set draws placeholders. No HUD. Music
  `stage_hardsurface_pixel` ("Iron Lattice", 150 bpm); boss music
  `boss_hardsurface_pixel` ("Lattice Siege", 164 bpm). No track: the tiled
  `ParallaxBackdrop` is used. `assets/level2/` holds the sprite PNGs, contact
  sheets and `build*.py` generators plus `ambient/`, `backgrounds/` and
  `boss_bg/` folders; several enemy/sprite keys (`dart`, `weaver`, `spinner`,
  `enemy_turret`) resolve from the audition folder.
- `data/stages/stage_2.tres`: 30 waves from 1.5 s to 47.7 s,
  `duration = 48.0`, scroll 95 px/s, layer speeds 8/24/62/160,
  mid-boss `gatekeeper` at 31.5 s, boss `dreadnought` ("Dreadnought").
- Enemies: `dart`, `weaver`, `walker`, `carrier`, `hatch`, `spinner`, `turret`,
  `mine`, `sniper`, `bomber`, `shieldbearer`, `splitter`, `lancer`, `stalker`,
  `pulsar`, `swarmling`, `hornet`, `orbiter`, `sentinel`.
- Bosses: both hull PNGs are three-pose strips that resolve one frame per
  phase, the same as `level1_keys`; their own core keys have no level 2 file
  and the art set has no fallback, so the cores are placeholders (see "Boss
  phase poses and core sprites").

## Level 3: Crimson Vein

- `data/levels/level_3.tres`, `order = 3`.
- Art `data/art/blood_flesh.tres`: `root_dir = assets/level3`, searches
  `assets/level2`, fallback `neon_synthwave`, key map `level1_keys`,
  `fit_to_size`, 12 fps. Palette `blood_flesh` (crimson, maroon, bone,
  bile-amber); tint `data/vfx/tints/blood_flesh.tres` (warm red, glow below
  neon) carrying the `blood`, `blood_dark` and `bile` roles. The `blood` role
  turns gore effects on.
- Backgrounds: `bg_layer_0..2` at 8/24/62, which resolve through the neon
  fallback chain (not the bespoke `bg_l3a_*` layers in
  `assets/level3/backgrounds/`, which are not wired). `boss_backgrounds` names
  `bg_l1b_far`, `bg_l1b_mid` and `bg_l1b_near`; the aliases resolve them to
  `assets/level3/boss_bg/{far,mid,near}.png` at 6/22/54 px/s. Music
  `stage_blood_flesh` ("Crimson Vein", 100 bpm); boss music `boss_blood_flesh`
  ("Vein Choir", 126 bpm). No HUD.
- `data/stages/stage_3.tres`: 48 waves. The first 30 reuse stage 2's time,
  count, interval, formation and path values, but every slot uses a different
  enemy; `weaver` is the only stage 2 id left, now in the 25.0 s slot, kept for
  the typing roster. Eighteen extra blood waves run from 55 s to 97 s. The
  waves array is not stored in time order; `StageDirector` sorts spawns by time
  (`src/stage/stage_director.gd:167`). The raw `duration` field is still
  `48.0`; on a track `LevelTrackDef.compose_stage()` recomputes the duration so
  the boss warning lands at the arena. Scroll 95 px/s.
- Enemies (22): `plasma_cell`, `weaver`, `vein_crawler`, `clotter`,
  `marrow_turret`, `leech`, `bile_spitter`, `platelet_mine`, `antibody`,
  `tapeworm_head`, `sickle_cell`, `parasite`, `fibrin_weaver`, `macrophage`,
  `thrombus`, `lymph_node`, `neutrophil`, `dendritic_cell`, `prion`,
  `mast_cell`, `eosinophil`, `basophil`.
- Mid-boss `clot_colossus` at 31.5 s; end boss `heart_of_the_vein`
  ("Heart of the Vein"). Hull poses and core: see "Boss phase poses and core
  sprites".
- Track `data/levels/tracks/level_3_track.tres`, art root
  `assets/level3/track`, 6 x 2048 px (12288 px): `s01_vein_gate` "Vein Gate",
  `s02_artery_tunnel` "Artery Tunnel", `s03_heart_chamber` "Heart Chamber",
  `s04_marrow_falls` "Marrow Falls", `s05_clot_fields` "Clot Fields",
  `s06_womb_arena` "Womb Arena" (boss arena); visual only, no waves or terrain.
  Every segment folder ships `sky`, `far`, `mid` and `near` PNGs.
  `assets/level3/` holds the enemy/boss/bullet/pickup PNGs plus `ambient/`,
  `backgrounds/`, `boss_bg/`, `gore/`, `setpieces/` and `track/`.

## Level 4: Cel Shock

- `data/levels/level_4.tres`, `order = 4`.
- Art `data/art/toon_cel.tres`: `root_dir = assets/level4`, searches
  `assets/level3`, `assets/level2`, `assets/auditions/toon_cel`, fallback
  `neon_synthwave`, key map `level1_keys`, `fit_to_size`, 12 fps. Palette
  `toon_cel`; tint `data/vfx/tints/toon_cel.tres` with the `ink`, `halftone`
  and `pop` roles, over-bright 1.12 and glow below neon (intensity 0.9,
  strength 0.95). It has no `blood` role, so gore stays off.
- Backgrounds: `bg_layer_0..2` at 8/24/62 as the no-track fallback, resolving
  through the neon fallback chain (there is no `assets/level4/backgrounds/`
  folder). `boss_backgrounds` is set: `bg_l1b_far`, `bg_l1b_mid`, `bg_l1b_near`
  alias to `assets/level4/boss_bg/{far,mid,near}.png` at 6/22/54 px/s. No HUD.
  Music `stage_toon_cel` ("Ink & Bounce", 156 bpm).
- `data/stages/stage_4.tres`: 54 waves from 1.5 s to 145.0 s,
  `duration = 180.0`, scroll 95 px/s, layer speeds 8/24/62/160. The first 30
  entries keep stage 2's times, counts, intervals, formations and paths with a
  toon enemy in every slot; 24 extra waves run from 55 s to 145 s (21 toon plus
  the three stage 2 ids kept for the typing roster). Mid-boss
  `windup_giant` at 80.0 s, end boss `ink_tyrant` ("Ink Tyrant"), warning
  2.5 s. On the track the composed warning moves to the arena approach.
- Enemies (18): the 15 toon ids `rubber_drone`, `ink_blot`, `windup_toy`,
  `paint_can`, `comic_bubble`, `balloon_bomber`, `jelly_blob`,
  `crayon_sprinter`, `stamp_press`, `pencil_dart`, `sticker_swarm`,
  `eraser_block`, `glue_gunner`, `scribble_wisp`, `origami_crane`, plus stage 2
  ids `dart` (98.0 s), `weaver` (114.0 s) and `spinner` (139.0 s), kept for the
  typing roster.
- Bosses: `windup_giant` and `ink_tyrant` use their own two/three-pose hulls
  and six-frame core strips (see "Boss phase poses and core sprites").
- Track `data/levels/tracks/level_4_track.tres`, art root
  `assets/level4/track`, 8 x 2048 px (16384 px), each segment listing
  `sky`/`far`/`mid`/`near`: `s01_ink_gate` "Ink Gate", `s02_cel_boulevard`
  "Cel Boulevard", `s03_comic_city` "Comic City", `s04_candy_chasm`
  "Candy Chasm", `s05_balloon_sky` "Balloon Sky", `s06_paint_factory`
  "Paint Factory", `s07_pop_canyon` "Pop Canyon", `s08_toon_arena` "Toon Arena"
  (boss arena). Visual only: no waves, no terrain. Every segment folder ships
  all four layer PNGs.
- Art folders: `assets/level4/` holds the 15 referenced `enemy_<id>.png` files,
  the `boss_windup_giant`/`boss_ink_tyrant` hulls and their `_core` strips, the
  five `bullet_enemy_*` PNGs, the capsule/medal/bomb pickups, `ambient/`,
  `setpieces/`, `boss_bg/` and `track/` (four `_build_*` folders plus eight
  segment folders).

## Level 5: Hive Forge

- `data/levels/level_5.tres`, `order = 5`.
- Art `data/art/biomech.tres`: `root_dir = assets/level5`, searches
  `assets/level4`, `assets/level3`, `assets/level2`, fallback
  `neon_synthwave`, key map `level1_keys`, `fit_to_size`, 12 fps, no audition
  search dir. Palette `biomech`; tint `data/vfx/tints/biomech.tres` (green-amber
  `Color(0.82, 1.08, 0.68, 1)`) with the `bile`, `explosion` and `steam` roles
  and no `blood` role.
- Backgrounds: `bg_layer_0..2` at 8/24/62 as the no-track fallback, resolving
  through the neon fallback chain (there is no `assets/level5/backgrounds/`
  folder). `boss_backgrounds` is set: `bg_l1b_far`, `bg_l1b_mid`,
  `bg_l1b_near` alias to `assets/level5/boss_bg/{far,mid,near}.png` at
  6/22/54 px/s. No HUD. Music `stage_biomech` ("Marrow Engine", 96 bpm).
- `data/stages/stage_5.tres`: 64 waves from 0.8 s to 139.6 s,
  `duration = 180.0`, scroll 95 px/s, layer speeds 8/24/62/160. It keeps every
  stage 2 enemy/time pair (all 30 waves and all 19 stage 2 ids) and interleaves
  34 biomech waves. Mid-boss `hive_guardian` at 82.0 s, end boss `forge_core`
  ("Forge Core"), warning 2.5 s (default). On the track the composed warning
  moves to the arena approach.
- Enemies (34): the 19 stage 2 ids plus `piston_crawler`, `sinew_whip`,
  `chrome_wasp`, `nerve_spitter`, `bone_turret`, `forge_drone`,
  `coolant_leech`, `rivet_mine`, `gear_grinder`, `steam_vent`, `cable_snake`,
  `hive_cell`, `marrow_pump`, `slag_spitter` and `synapse_node`.
- Bosses: `hive_guardian` and `forge_core` use their own two/three-pose hulls
  and six-frame core strips (see "Boss phase poses and core sprites").
- Track `data/levels/tracks/level_5_track.tres`, art root
  `assets/level5/track`, 8 x 2048 px (16384 px) using the four
  `default_layers`: `s01_bone_gate` "Bone Gate", `s02_sinew_corridor`
  "Sinew Corridor", `s03_piston_heart` "Piston Heart", `s04_coolant_veins`
  "Coolant Veins", `s05_hive_forge` "Hive Forge", `s06_neural_spire`
  "Neural Spire", `s07_chrome_gullet` "Chrome Gullet", `s08_core_arena`
  "Core Arena" (boss arena). Visual only: no waves, no terrain. Every segment
  folder ships all four layer PNGs.
- Art folders: `assets/level5/` holds the 15 referenced `enemy_<id>.png` files,
  the `boss_hive_guardian`/`boss_forge_core` hulls and their `_core` strips,
  the five `bullet_enemy_*` PNGs, the capsule/medal/bomb pickups, `ambient/`,
  `setpieces/`, `boss_bg/` and `track/` (four `_build_*` folders plus eight
  segment folders).

## Defined but not in a stage

No `StageDef` wave, `mid_boss` or `boss` field references these:

- **Enemies:** `brood_pod`, `scatterling`, `sower`, plus the variant defs
  `bomber_heavy`, `dart_swarm`, `forge_drone_elite`, `hornet_elite`,
  `ink_blot_elite`, `lancer_elite`, `plasma_cell_elite`,
  `rubber_drone_swarm`, `slag_spitter_heavy`, `sniper_elite`,
  `swarmling_pack` and `vein_crawler_heavy`. (`brood_pod`'s art key is used by
  boss parts, but no wave spawns the enemy def; the variant defs are covered by
  their unit tests, but no stage spawns them.)
- **Bosses:** `aneurysm`, `hive_mother`, `leech_queen`, `overseer`,
  `plaque_titan`, `seraph_engine`, `twin_lattice`.

All 15 toon enemies, all 15 biomech enemies and every blood enemy (the five
own-key and 16 borrowed-key ones) are wired into their stages.

## Borrowed sprite keys

Level 4 and level 5 enemy defs now name their own `enemy_<id>` keys, which are
documented in `docs/ASSET_CONTRACT.md` and drawn from `assets/level4` /
`assets/level5`. Level 3 still borrows earlier art for 16 blood extras, so
their bespoke `enemy_<id>.png` files exist but are not drawn:

| Blood enemy | `sprite_key` used |
|---|---|
| `antibody` | `enemy_stalker` |
| `basophil` | `enemy_clotter` |
| `bile_spitter` | `enemy_brood_pod` |
| `dendritic_cell` | `enemy_orbiter` |
| `eosinophil` | `enemy_plasma_cell` |
| `fibrin_weaver` | `enemy_weaver` |
| `lymph_node` | `enemy_clotter` |
| `macrophage` | `enemy_clotter` |
| `mast_cell` | `enemy_pulsar` |
| `neutrophil` | `enemy_plasma_cell` |
| `parasite` | `enemy_swarmling` |
| `platelet_mine` | `enemy_mine` |
| `prion` | `enemy_swarmling` |
| `sickle_cell` | `enemy_hornet` |
| `tapeworm_head` | `enemy_weaver` |
| `thrombus` | `enemy_clotter` |

- Base enemies `hatch` and `walker` also use `sprite_key = "enemy_turret"`
  (levels 2 and 5).
- **Unwired bosses.** Every unwired boss except `twin_lattice` uses its own
  hull and core keys (`boss_aneurysm`/`boss_aneurysm_core`,
  `boss_hive_mother`/`boss_hive_mother_core`,
  `boss_leech_queen`/`boss_leech_queen_core`,
  `boss_overseer`/`boss_overseer_core`,
  `boss_plaque_titan`/`boss_plaque_titan_core`,
  `boss_seraph_engine`/`boss_seraph_engine_core`); `twin_lattice` uses
  `boss_core_warden` and `boss_core_warden_core`. `boss_aneurysm` and
  `boss_aneurysm_core` are in `docs/ASSET_CONTRACT.md`.

## Open items

- **Stage 2 opening enemies.** Stage 5 is the only stage that still spawns all
  of stage 2's opening enemies: all 30 stage 2 waves and all 19 ids are kept,
  interleaved with the 34 biomech waves. Stages 3 and 4 keep the timing/
  formation skeleton but swap the opening enemies, except for the typing
  rosters: stage 3 leaves `weaver` at 25.0 s; stage 4 leaves `dart` (98.0 s),
  `weaver` (114.0 s) and `spinner` (139.0 s).
- **Level 2 placeholder art.** The hull pose strips resolve per phase, but
  `hardsurface_pixel` has no fallback, so `boss_gatekeeper_core`,
  `boss_dreadnought_core`, `hit_flash`, `capsule` and `bullet_enemy_needle`
  resolve to placeholders.
- **Level 2 boss backdrop keys.** `level_2.tres` names `bg_l2b_far`/
  `bg_l2b_mid`/`bg_l2b_near`, but its art set uses `audition_keys`, which has
  no `bg_l2b_*` aliases. The bespoke `assets/level2/boss_bg/{far,mid,near}.png`
  files exist, but no `bg_l2b_*.png` does, so the runtime boss set draws
  placeholders. `level1_keys` carries the aliases, and
  `tests/levels/test_level2_boss_backdrop.gd` resolves them through that map.
- **Smoke strip unused.** `smoke_puff_strip6.png` ships in all four level
  folders but no `VfxDef` flipbook references the `smoke_puff` key; explosions
  use the separate `smoke` particle texture.
- **Level 3 bespoke enemy PNGs.** The 16 blood extras in the borrowed-key table
  ship their own `enemy_<id>.png` files, but the defs name the borrowed key,
  so those files are not drawn.
- **Data hygiene.** Stage 3's wave array is not chronological (the director
  sorts spawns), and stage 4 keeps 16 stage 2 enemy `ext_resource` entries that
  no wave uses. Neither changes gameplay.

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
   not. Level 4/5 added hull and six-frame core rows for
   `boss_windup_giant`, `boss_ink_tyrant`, `boss_hive_guardian` and
   `boss_forge_core`; their enemy defs name their own documented keys. Level 3
   still borrows earlier enemy keys for the blood extras. Track art is governed
   by `docs/art/LEVEL_TRACK_SPEC.md` instead of the contract table.
5. **Tests and run.** Add `tests/levels/test_level_<N>.gd` with the named
   contract tests (validates, keeps the neon protagonist, track segments and
   ids, stage waves name known enemies; level 3 also checks order and the tint
   role). Run `tools/run_tests.sh -gselect=test_level_<N>.gd`, then the whole
   suite, and film with `film.bat -Autoplay -Seed 7 -Level level_<N>`.
