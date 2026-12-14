# Asset contract: sprites for Shotty Pew Pew 2

This is the contract between the game and the art workers who render art in
Blender. Art arrives in two ways:

- **Level art sets.** Each level is a `LevelDef` (`data/levels/<id>.tres`). It
  points at an **art set** (`data/art/<style>.tres`), and the art set lists the
  folders to read.
- **Style auditions.** These are folders you can switch to live.

Code never hard-codes a PNG path. Paths live only in those `.tres` files. Code
asks for **keys** (`player_ship`, `hud_frame`, `explosion_small`...), and the
level's art set and its key map turn a key into a file.

`tests/skins/test_asset_contract.gd` fails if the game ever asks for a sprite key
that isn't listed here.

## Where files go

- **Level 1 (neon synthwave): `assets/level1/`.**
  - The art workers own this folder. Use any sub-folders you like (`ships/`,
    `enemies/`, `bg/`...): the art set searches up to four levels deep, skipping
    folders whose names start with `.` or `_`.
  - Level 1's art set (`data/art/neon_synthwave.tres`) searches
    `res://assets/level1` and `res://assets/level1/extras` (new enemy and boss
    art) with the key map `data/art/level1_keys.tres`.
  - Any key it can't find goes to its `fallback` art set,
    `data/art/neon_synthwave_audition.tres`. That set reads
    `res://assets/auditions/neon_synthwave` with the audition key map and the
    audition's own scales. Anything missing there too gets the built-in
    placeholder.
- **The protagonist.** The neon player ship is the hero in every level.
  `data/art/protagonist_neon.tres` answers the hero's keys before the level's own
  art set: `player_ship`, `player_ship_bank_up`, `player_ship_bank_down`,
  `player_ship_hero`, `option`, `bullet_player`, `bullet_missile` and `shield`.
  It reads the same folders and falls back the same way. A later level's art set
  may include a ship; it's ignored.
- **Later levels** (hard-surface pixel, low-poly flat, toon, biomech) each get an
  `assets/level<N>/` folder and their own art set. That needs a new
  `data/levels/level_<N>.tres` and no code (see BACKLOG LVL tickets).
- **Auditions:** `assets/auditions/<style>/`, one folder per style, on the art
  workers' own branch. Code workers never touch it.
  - Every folder under `assets/auditions/` or `assets/skins/` becomes a selectable
    style. The folder name is the id (`--skin=<style>`).
  - **F3 / F4** cycle styles. The first entry, "Level art", follows the current
    level.
  - An optional `skin.tres` (a `SkinDef`) in the folder overrides the defaults.

### Names: contract keys or your own

Name files after the keys below, or keep your own names and add them to the art
set's key map (`ArtKeyMap`). The key itself is always tried first, then its
aliases in order. A list that names the key itself is used exactly as written.

Level 1 (`data/art/level1_keys.tres`) translates the art workers' names:

| Level 1 file | Used for game key(s) |
|---|---|
| `option_orb` | `option` |
| `bullet_vulcan` | `bullet_player` |
| `missile_homing` | `bullet_missile` |
| `shield_bubble` | `shield` |
| `enemy_drone` | `enemy_spinner` |
| `enemy_gunship` | `enemy_weaver` |
| `boss_final` / `boss_final_core` | `boss_core_warden` / `boss_core_warden_core` |
| `powerup_capsule` | `capsule` |
| `enemy_bullet_large` | `bullet_enemy_round`, `bullet_enemy_big` |
| `enemy_bullet_small` | `bullet_enemy_violet`, `bullet_enemy_curve` |
| `enemy_needle` | `bullet_enemy_needle` |
| `card_frame_common` / `_rare` / `_legendary` | `card_common` / `card_uncommon` / `card_rare` |
| `mut_*` | `card_icon_<upgrade id>` (one row per upgrade) |

`enemy_dart`, `enemy_turret`, the backgrounds, HUD, fonts, slot icons, FX,
beam segments and the player's bank and hero sprites already use their game
keys. `boss_mid`, `enemy_mine`, `enemy_carrier`, `pickup_*`, `icon_bomb`,
`card_frame_epic`, `charge_orb`, `plasma_ball`, `torpedo_photon`,
`laser_pulse`, `wavy_beam_segment`, `lightning_segment` and the player's
`_thrust` and `_damage` strips are in the set but no gameplay uses them yet.

The audition key map (`data/art/audition_keys.tres`) does the same for the
shared audition names:

| Audition name | Used for game key(s) |
|---|---|
| `player_ship` | `player_ship` |
| `enemy_drone` | `enemy_dart`, `enemy_spinner` |
| `enemy_gunship` | `enemy_weaver`, `enemy_turret` |
| `boss_core` | `boss_core_warden` |
| `bullet_player` | `bullet_player` |
| `bullet_enemy` | `bullet_enemy_round`, `_violet`, `_big`, `_curve` |
| `bg_layer_far` / `_mid` / `_near` | level 1 background layers (`bg_l1a_*`, `bg_l1b_*`) and `bg_layer_0..2` |

### Size: fitted, not fixed

Level art sets use `fit_to_size`. Each sprite is scaled to fit its logical size
below, keeping its aspect ratio, then multiplied by the set's `fit_scale` and
optional per-key `key_scales`. Any resolution works, but **2x the logical size**
stays crisp at 1440p and 4K. Folders without a `skin.tres` are also fitted.

## Global rules

| Rule | Value |
|---|---|
| Format | PNG, 8-bit RGBA, straight (non-premultiplied) alpha, transparent background |
| Camera | Orthographic, pure side view (camera on the -Y axis looking +Y in Blender, Z up). No perspective and no tilt. |
| Facing | Everything faces **right** (+X), including enemies. The game mirrors enemies at runtime. |
| Scale | Render at **2x** the logical size listed below (recommended). Level art is fitted to the logical size; plain `skin.tres` styles draw at `pixel_scale = 0.5` in a 1280x720 logical view. |
| Pivot | The sprite's centre is its pivot and roughly its hitbox centre. Keep the silhouette centred, with 4–8 px of transparent margin. |
| Lighting | Key light from the upper left. No baked drop shadows on the background. Bake rim light and emissive bits into the colour. |
| Glow | Don't paint bloom halos into sprites. The engine adds HDR glow. Paint emissive parts (engines, cores, eyes) bright and saturated so they bloom. |
| Colour language | Player side: cyans, teals and whites. Enemies: reds, magentas and purples. Enemy bullets must read instantly against every background layer. |

## Animation strips and normal maps

- **Static sprite:** `<key>.png`.
- **Animated strip:** `<key>_strip<N>.png`, with N frames of equal width laid out
  left to right in one row. Example: `enemy_dart_strip4.png` at 352x56 is four
  88x56 frames. Plays at `anim_fps` and loops.
- **Strips without the suffix** (the level 1 set keeps its own names) are declared
  in the art set's key map:
  - `frame_counts`: frames in the file.
  - `loop_frames`: how many leading frames make one looping pose.
  - `flash_frames`: the frame shown while the sprite flashes from a hit.
  - Level 1 enemies are 3 frames, `loop_frames` 2 and flash frame 2: idle A and
    idle B loop, and the whitened third frame shows on hits.
- **Poses:** a strip with `loop_frames` 1 holds one frame per pose. The boss hull
  shows pose = boss phase (`boss_final`: shields up, shields shattered,
  overload). The bank strips show pose 0 (slight) then pose 1 (full).
- **Normal map (optional):** the same name plus `_n` (`player_ship_n.png`,
  `enemy_dart_strip4_n.png`), same size, tangent space, OpenGL convention (green
  up). With a normal map, 2D lights (explosions, beams, engine glow) light the
  sprite.
- Bullets are static: use `<key>.png` only, not strips.

## Sprite keys

Sizes are **logical** pixels. The PNG is 2x this.

### Player

| Key | Logical size | PNG at 2x | Frames | Notes |
|---|---|---|---|---|
| `player_ship` | 64x32 | 128x64 | 1 or strip 2–4 (engine flicker) | Nose at the right edge. The engine sits at the left edge; the game adds a light there. |
| `player_ship_bank_up` / `player_ship_bank_down` | 64x32 | 128x64 per pose | 2 poses (slight, full) | Shown while the ship climbs or dives. Optional: without them the neutral ship is used. |
| `player_ship_hero` | 160x80 | 320x160 or more | 1 | Menu-resolution ship for the title screen. |
| `option` | 22x22 | 44x44 | strip 4–8 recommended | Gradius "Multiple" orb, which trails the ship. Should look hot and round. |
| `shield` | 68x68 | 136x136 | 1 | Shield bubble drawn around the ship under the ripple shader. |

### Enemies

| Key | Logical size | PNG at 2x | Frames | Notes |
|---|---|---|---|---|
| `enemy_dart` | 44x28 | 88x56 | 1 or strip 2–4 | Fast fodder that flies in formations. |
| `enemy_weaver` | 44x44 | 88x88 | 1 or strip 4 | Sine-wave flyer that fires aimed shots. |
| `enemy_turret` | 44x40 | 88x80 | 1 | Sits on the floor. Draw the base at the bottom edge with the barrel up and left. |
| `enemy_spinner` | 60x60 | 120x120 | strip 8 (rotation) | Parks and sprays spirals. A rotating rim reads best. |
| `enemy_sniper` | 96x48 | 192x96 | 1 | Parks at the right edge, telegraphs, then fires one fast aimed shot. Long barrel. (ENM-3) |
| `enemy_splitter` | 96x64 | 192x128 | 1 | A pod of three clamped darts that bursts into three darts when killed. (ENM-5) |
| `boss_gatekeeper` | 384x256 | 1152x256 (3x 384x256) | 3 (1 pose per phase) | Mid-boss: two gate pods around a core slit. Hitboxes in `data/bosses/gatekeeper.tres`. (BOS-3, ART-POSE2) |
| `boss_dreadnought` | 512x256 | 1536x256 (3x 512x256) | 3 (1 pose per phase) | Long battleship with three turret bumps and a glowing core. Hitboxes in `data/bosses/dreadnought.tres`. (BOS-4, ART-POSE2) |
| `boss_overseer` | 320x320 | 960x320 (3x 320x320) | 3 (1 pose per phase) | Floating eye-fortress with two side pods and a ring of armor plates. Hitboxes in `data/bosses/overseer.tres`. (BOS-5, ART-POSE2) |
| `boss_hive_mother` | 288x224 | 576x224 (2x 288x224) | 2 (1 pose per phase) | Insectoid mid-boss mothership with two egg sacs. Hitboxes in `data/bosses/hive_mother.tres`. (BOS-6, ART-POSE2) |
| `boss_seraph_engine` | 384x288 | 1152x288 (3x 384x288) | 3 (1 pose per phase) | Winged end boss. Hitboxes in `data/bosses/seraph_engine.tres`. (BOS-7, ART-POSE2) |
| `enemy_lancer` | 96x48 | 192x96 | 1 | Slim lance-nosed interceptor that telegraphs, then dashes at the player. (ENM-6) |
| `enemy_bomber` | 128x64 | 256x128 | 1 | Wide-bellied bomber with a bomb bay; flies high and drops slow bombs. (ENM-7) |
| `enemy_shieldbearer` | 96x64 | 192x128 | 1 | Gunship with a big curved shield on its front; shots from the front are absorbed. (ENM-8) |
| `pickup_medal` | 32x32 | 64x64 | 1 | Gold medal for the medal chain. (PICK-1) |
| `pickup_bomb` | 32x32 | 64x64 | 1 | Red-orange bomb capsule that cancels enemy bullets and chips enemies on screen. (PICK-2) |
| `enemy_pulsar` | 80x80 | 160x160 | 1 | Round reactor-core drone with a ring emitter; parks and fires full bullet rings. (ENM-9) |
| `enemy_stalker` | 80x64 | 160x128 | 1 | Hunched hunter drone with one targeting eye; tracks the player's height and fires aimed bursts. (ENM-10) |
| `enemy_swarmling` | 32x32 | 64x64 | 1 | Tiny fast fodder drone that comes in big weaving groups. (ENM-11) |
| `boss_overseer_core` | 64x64 | 128x128 | 1 | The Overseer's glowing iris core. (BOS-5) |
| `enemy_hornet` | 80x48 | 160x96 | 1 | Wasp-like striker; sprays a short fan, then dashes at the player. (ENM-12) |
| `enemy_sower` | 80x56 | 160x112 | 1 | Seeder craft that leaves slow lingering seed bullets behind it. (ENM-13) |
| `enemy_brood_pod` | 96x96 | 192x192 | 1 | Slow bulbous pod that releases swarmlings when killed. (ENM-14) |
| `enemy_orbiter` | 64x64 | 128x128 | 1 | Four-armed emitter drone; holds and fires a rotating 4-way cross. (ENM-15) |
| `enemy_sentinel` | 96x72 | 192x144 | 1 | Heavy mini-gunship; hovers and fires aimed triples. (ENM-16) |
| `enemy_leech` | 56x40 | 112x80 | 1 | Blood level: glistening segmented leech that drifts toward the player. (ENM-18) |
| `enemy_clotter` | 80x80 | 160x160 | 1 | Blood level: swollen blood sac that bursts into a slow ring. (ENM-18) |
| `enemy_vein_crawler` | 72x56 | 144x112 | 1 | Blood level: chitinous walker that spits short aimed bursts. (ENM-18) |
| `enemy_scatterling` | 56x48 | 112x96 | 1 | Fast fodder that scatters a short spray when hit. (ENM-17) |
| `enemy_marrow_turret` | 64x56 | 128x112 | 1 | Blood level: bony turret that fires a 3-way bone-shard spread. (ENM-19) |
| `enemy_plasma_cell` | 32x32 | 64x64 | 1 | Blood level: fast red-blood-cell fodder in wavy groups. (ENM-19) |
| `enemy_antibody` | 56x56 | 112x112 | 1 | Level 3 blood: Y-shaped antibody hunter that homes on the player and fires aimed darts. |
| `enemy_basophil` | 52x46 | 104x92 | 1 | Level 3 blood: pale-violet basophil that drifts straight in and drops a medal. |
| `enemy_bile_spitter` | 56x48 | 112x96 | 1 | Level 3 blood: wave-riding spitter that lobs bile globs. |
| `enemy_dendritic_cell` | 50x44 | 100x88 | 1 | Level 3 blood: homing dendritic cell that chases the player's lane. |
| `enemy_eosinophil` | 46x40 | 92x80 | 1 | Level 3 blood: wide-sine flyer that sheds eosinophil granules. |
| `enemy_fibrin_weaver` | 52x44 | 104x88 | 1 | Level 3 blood: weaver that parks and spins a fibrin web. |
| `enemy_lymph_node` | 56x52 | 112x104 | 1 | Level 3 blood: lymph node that parks and bursts a lymph ring. |
| `enemy_macrophage` | 72x64 | 144x128 | 1 | Level 3 blood: slow armoured macrophage blocker. |
| `enemy_mast_cell` | 48x48 | 96x96 | 1 | Level 3 blood: parked mast cell that bursts histamine rings. |
| `enemy_neutrophil` | 44x38 | 88x76 | 1 | Level 3 blood: fast curving neutrophil that spits aimed pairs. |
| `enemy_parasite` | 24x20 | 48x40 | 1 | Level 3 blood: tiny homing parasite fodder. |
| `enemy_platelet_mine` | 40x40 | 80x80 | 1 | Level 3 blood: drifting platelet mine that bursts on death. |
| `enemy_prion` | 26x22 | 52x44 | 1 | Level 3 blood: tiny fast prion that weaves on a sine. |
| `enemy_sickle_cell` | 48x40 | 96x80 | 1 | Level 3 blood: sickle cell that sweeps a sine and fires a slash. |
| `enemy_tapeworm_head` | 72x48 | 144x96 | 1 | Level 3 blood: tapeworm head that rides a wide sine and drops a medal. |
| `enemy_thrombus` | 80x70 | 160x140 | 1 | Level 3 blood: slow heavy thrombus blocker. |
| `enemy_bone_turret` | 24x22 | 48x44 | 1 | Level 5 biomech: parked Bone Turret emplacement with fanned barrels. |
| `enemy_cable_snake` | 24x22 | 48x44 | 1 | Level 5 biomech: Cable Snake that slithers on a wide sine. |
| `enemy_chrome_wasp` | 24x22 | 48x44 | 1 | Level 5 biomech: Chrome Wasp striker that sprays then dashes. |
| `enemy_coolant_leech` | 24x22 | 48x44 | 1 | Level 5 biomech: Coolant Leech that drifts in a tight sine. |
| `enemy_forge_drone` | 24x22 | 48x44 | 1 | Level 5 biomech: Forge Drone, a streamlined straight-flying swarm unit. |
| `enemy_gear_grinder` | 24x22 | 48x44 | 1 | Level 5 biomech: Gear Grinder, a heavy cogwheel ram that rolls through. |
| `enemy_hive_cell` | 24x22 | 48x44 | 1 | Level 5 biomech: Hive Cell pod that bursts into a slow ring on death. |
| `enemy_marrow_pump` | 24x22 | 48x44 | 1 | Level 5 biomech: Marrow Pump emplacement that pulses full bullet rings. |
| `enemy_nerve_spitter` | 24x22 | 48x44 | 1 | Level 5 biomech: Nerve Spitter that homes and spits aimed pairs. |
| `enemy_piston_crawler` | 24x22 | 48x44 | 1 | Level 5 biomech: Piston Crawler that rides the scroll and spits bursts. |
| `enemy_rivet_mine` | 24x22 | 48x44 | 1 | Level 5 biomech: Rivet Mine that drifts and bursts on death. |
| `enemy_sinew_whip` | 24x22 | 48x44 | 1 | Level 5 biomech: Sinew Whip that sweeps wide and fires one fast shot. |
| `enemy_slag_spitter` | 24x22 | 48x44 | 1 | Level 5 biomech: Slag Spitter that crawls in a wave and spits a fan. |
| `enemy_steam_vent` | 24x22 | 48x44 | 1 | Level 5 biomech: Steam Vent floor emplacement that fires puffs. |
| `enemy_synapse_node` | 24x22 | 48x44 | 1 | Level 5 biomech: Synapse Node that hovers and fires a fast aimed shot. |
| `enemy_rubber_drone` | 24x22 | 48x44 | 1 | Level 4 toon: bouncy rubber drone that fires an aimed pair. |
| `enemy_ink_blot` | 24x22 | 48x44 | 1 | Level 4 toon: drifting ink blot that spits a narrow spread. |
| `enemy_windup_toy` | 24x22 | 48x44 | 1 | Level 4 toon: clockwork toy that marches in, then dashes. |
| `enemy_paint_can` | 24x22 | 48x44 | 1 | Level 4 toon: paint-can turret that sprays colour. |
| `enemy_comic_bubble` | 24x22 | 48x44 | 1 | Level 4 toon: speech-bubble floater. |
| `enemy_balloon_bomber` | 24x22 | 48x44 | 1 | Level 4 toon: balloon bomber that drops slow bombs. |
| `enemy_jelly_blob` | 24x22 | 48x44 | 1 | Level 4 toon: wobbling jelly blob. |
| `enemy_crayon_sprinter` | 24x22 | 48x44 | 1 | Level 4 toon: crayon-nosed sprinter that dashes. |
| `enemy_stamp_press` | 24x22 | 48x44 | 1 | Level 4 toon: heavy stamp press turret. |
| `enemy_pencil_dart` | 24x22 | 48x44 | 1 | Level 4 toon: pencil-shaped dart interceptor. |
| `enemy_sticker_swarm` | 24x22 | 48x44 | 1 | Level 4 toon: die-cut sticker fodder that comes in groups. |
| `enemy_eraser_block` | 24x22 | 48x44 | 1 | Level 4 toon: eraser block with a three-way spread. |
| `enemy_glue_gunner` | 24x22 | 48x44 | 1 | Level 4 toon: glue-bottle turret with a sticky arc lob. |
| `enemy_scribble_wisp` | 24x22 | 48x44 | 1 | Level 4 toon: scribble wisp with an aimed shot. |
| `enemy_origami_crane` | 24x22 | 48x44 | 1 | Level 4 toon: folded-paper crane gliding in a wave. |
| `boss_heart_of_the_vein` | 352x320 | 1056x320 strip (3x 352x320) | 3 (one pose per phase) | Blood level end boss: a beating heart (Pulse, Arteries, Bleed-out). Hitboxes in `data/bosses/heart_of_the_vein.tres`. (BOS-8, ART-POSE3) |
| `boss_clot_colossus` | 256x224 | 512x224 strip (2x 256x224) | 2 (one pose per phase) | Blood level mid-boss: a massive clot (Spray, Globs). Hitboxes in `data/bosses/clot_colossus.tres`. (BOS-9, ART-POSE3) |
| `boss_leech_queen` | 288x224 | 576x224 strip (2x 288x224) | 2 (one pose per phase) | Blood level mid-boss: bloated leech matriarch (Spit, Brood). Hitboxes in `data/bosses/leech_queen.tres`. (ART-POSE3) |
| `boss_plaque_titan` | 300x240 | 600x240 strip (2x 300x240) | 2 (one pose per phase) | Blood level mid-boss: calcified artery blockage (Shards, Slam). Hitboxes in `data/bosses/plaque_titan.tres`. (ART-POSE3) |
| `boss_aneurysm` | 280x250 | 560x250 strip (2x 280x250) | 2 (one pose per phase) | Blood level mid-boss: over-pressurized vessel sac (Drip, Burst). Hitboxes in `data/bosses/aneurysm.tres`. (ART-POSE3) |
| `boss_windup_giant` | 280x250 | 560x250 (2x 280x250 strip) | 2 (one pose per phase) | Level 4 toon mid-boss: a clockwork wind-up giant (poses: Windup, Overdrive), with hitboxes in `data/bosses/windup_giant.tres`. |
| `boss_ink_tyrant` | 360x320 | 1080x320 (3x 360x320 strip) | 3 (one pose per phase) | Level 4 toon end boss: a towering ink tyrant (poses: Ink Wash, Brush Burst, Overpaint), with hitboxes in `data/bosses/ink_tyrant.tres`. |
| `boss_hive_guardian` | 280x250 | 560x250 (2x 280x250 strip) | 2 (one pose per phase) | Level 5 biomech mid-boss: an armoured hive guardian (poses: Hive Volley, Overdrive), with hitboxes in `data/bosses/hive_guardian.tres`. |
| `boss_forge_core` | 360x320 | 1080x320 (3x 360x320 strip) | 3 (one pose per phase) | Level 5 biomech end boss: a furnace core ringed by pistons (poses: Furnace, Pistons, Overheat), with hitboxes in `data/bosses/forge_core.tres`. |
| `boss_windup_giant_core` | 53x53 | 106x106 | strip 6 (pulse) | Level 4 toon mid-boss core for the Windup Giant: a 318x53 strip of six 53x53 frames. |
| `boss_ink_tyrant_core` | 53x53 | 106x106 | strip 6 (pulse) | Level 4 toon end-boss core for the Ink Tyrant: a 318x53 strip of six 53x53 frames. |
| `boss_hive_guardian_core` | 53x53 | 106x106 | strip 6 (pulse) | Level 5 biomech mid-boss core for the Hive Guardian: a 318x53 strip of six 53x53 frames. |
| `boss_forge_core_core` | 53x53 | 106x106 | strip 6 (pulse) | Level 5 biomech end-boss core for the Forge Core: a 318x53 strip of six 53x53 frames. |
| `boss_heart_of_the_vein_core` | 53x53 | 106x106 | strip 6 (pulse) | Level 3 blood-flesh end-boss core for the Heart of the Vein: a 318x53 strip of six 53x53 frames. |
| `boss_clot_colossus_core` | 53x53 | 106x106 | strip 6 (pulse) | Level 3 blood-flesh mid-boss core for the Clot Colossus: a 318x53 strip of six 53x53 frames. |
| `boss_plaque_titan_core` | 53x53 | 106x106 | strip 6 (pulse) | Level 3 blood-flesh mid-boss core for the Plaque Titan: a 318x53 strip of six 53x53 frames. |
| `boss_aneurysm_core` | 53x53 | 106x106 | strip 6 (pulse) | Level 3 blood-flesh mid-boss core for the Aneurysm: a 318x53 strip of six 53x53 frames. |
| `boss_leech_queen_core` | 53x53 | 106x106 | strip 6 (pulse) | Level 3 blood-flesh mid-boss core for the Leech Queen: a 318x53 strip of six 53x53 frames. |
| `boss_gatekeeper_core` | 53x53 | 106x106 | strip 6 (pulse) | Level 1 mid-boss core for the Gatekeeper: a 318x53 strip of six 53x53 frames. |
| `boss_dreadnought_core` | 53x53 | 106x106 | strip 6 (pulse) | Level 2 end-boss core for the Dreadnought: a 318x53 strip of six 53x53 frames. |
| `boss_seraph_engine_core` | 53x53 | 106x106 | strip 6 (pulse) | Level 2 end-boss core for the Seraph Engine: a 318x53 strip of six 53x53 frames. |
| `boss_hive_mother_core` | 53x53 | 106x106 | strip 6 (pulse) | Level 2 mid-boss core for the Hive Mother: a 318x53 strip of six 53x53 frames. |

### Boss

| Key | Logical size | PNG at 2x | Frames | Notes |
|---|---|---|---|---|
| `boss_core_warden` | 300x220 | 600x440 | 1, or one pose per phase (3) | Armoured hull facing right; the game mirrors it so it faces the player. The weak point sits at logical offset (44, 0) from the mirrored centre (radius about 24): in the art, put the eye **left of centre** (about 70 px of a 512 px frame), with the cannons at the right reaching forward above and below an open lane to the eye. The hitboxes in `data/bosses/core_warden.tres` are fitted to the level 1 art. |
| `boss_core_warden_core` | 53x53 | 106x106 | strip 4–8 (pulse) | The glowing weak point (Gradius "core"), drawn over the eye. Make it the brightest thing on screen. |

### Pickups

| Key | Logical size | PNG at 2x | Frames | Notes |
|---|---|---|---|---|
| `capsule` | 22x22 | 44x44 | strip 2–4 (blink) | Red power capsule. Must read as a pickup, never as an enemy bullet. |

### Bullets

Drawn with one MultiMesh per bullet type, tinted by the bullet's colour and pushed
over-bright for glow. **Paint bullets white to light grey** with a brighter core, so
the tint and glow do the colouring.

| Key | Logical size | PNG at 2x | Notes |
|---|---|---|---|
| `bullet_player` | 30x9 | 60x18 | Tracer with a hot head on the right. |
| `bullet_missile` | 22x10 | 44x20 | Player missile body (a real sprite, not tinted). A smoke trail is added by VFX. |
| `bullet_enemy_round` | 18x18 | 36x36 | Round orb with a bright core and dark outline ring. |
| `bullet_enemy_violet` | 16x16 | 32x32 | Same family, smaller. |
| `bullet_enemy_needle` | 28x9 | 56x18 | Elongated, pointing right (rotated to its heading). |
| `bullet_enemy_big` | 34x34 | 68x68 | Slow, large orb. |
| `bullet_enemy_curve` | 14x14 | 28x28 | Small orb used in curving spirals. |

### Effects (flipbooks and beams)

Effects (`data/vfx/defs/*.tres`) name art keys in their `flipbook` and
`sprite_beam` blocks. Each strip plays once over the block's duration, additively,
on top of the procedural blocks, so an art set without them still gets the
procedural effect. A procedural block can set `skip_if_art` to step aside when a
key exists.

| Key | Frames | Used by |
|---|---|---|
| `explosion_small` | strip (8) | `explode_small`, `explode_missile` |
| `explosion_large` | strip (10) | `explode_medium`, `explode_boss`, `player_death` |
| `impact_spark` | strip (4) | `hit_spark`, `armor_spark` |
| `shockwave_ring` | strip (6) | `explode_boss`, `player_death`, `boss_phase` |
| `smoke_puff` | strip (6) | `explode_medium`, `explode_boss` (lingering smoke under the flash) |
| `hit_flash` | 1 | `shield_hit`, `capsule_collect` |
| `muzzle_flash` | strip (3) | `muzzle_shot` |
| `laser_beam_segment` | 1, tiles horizontally | `laser_beam` |
| `railgun_beam_segment` | 1, tiles horizontally | `rail_shot` |

### Background layers (parallax)

A level lists its own layers, back to front, in `LevelDef.backgrounds`. Each
`BackgroundLayerDef` has an art key, a speed, a tint, and a `front` flag (drawn in
front of ships). `LevelDef.boss_backgrounds` is an optional second list that
crossfades in on the boss warning and stays until the next sector. Level 1 uses:

| Key | Speed (px/s) | Notes |
|---|---|---|
| `bg_l1a_sky` | 6 | Synthwave horizon and sun. The only kind of layer allowed to be opaque. |
| `bg_l1a_far` | 16 | Wireframe mountain ridges. Transparent where there's nothing. Dimmed by its tint. |
| `bg_l1a_mid` | 34 | Neon city skyline. Dimmed further. |
| `bg_l1a_near` | 72 | Floor grid, rails and pylons, still behind the ships. |
| `bg_l1b_sky` | 6 | Boss approach: data storm sky. |
| `bg_l1b_far` | 16 | Broken arches. |
| `bg_l1b_mid` | 34 | Industrial towers. |
| `bg_l1b_near` | 72 | Heavy cables and conduits. |
| `bg_l2a_sky` | 8 | Level 2 Iron Lattice: opaque back layer (1920x1080, `assets/level2/backgrounds/`). |
| `bg_l2a_far` | 18 | Level 2 Iron Lattice: far silhouettes, mostly transparent (1920x1080, `assets/level2/backgrounds/`). |
| `bg_l2a_mid` | 34 | Level 2 Iron Lattice: mid structures, transparent centre (1920x1080, `assets/level2/backgrounds/`). |
| `bg_l2a_near` | 62 | Level 2 Iron Lattice: sparse foreground at the top and bottom edges only (middle 60% clear) (1920x1080, `assets/level2/backgrounds/`). |
| `bg_l3a_sky` | 6 | Level 3 Crimson Vein: opaque back layer (1920x1080, `assets/level3/backgrounds/`). |
| `bg_l3a_far` | 14 | Level 3 Crimson Vein: far silhouettes, mostly transparent (1920x1080, `assets/level3/backgrounds/`). |
| `bg_l3a_mid` | 30 | Level 3 Crimson Vein: mid structures, transparent centre (1920x1080, `assets/level3/backgrounds/`). |
| `bg_l3a_near` | 68 | Level 3 Crimson Vein: sparse foreground at the top and bottom edges only (middle 60% clear) (1920x1080, `assets/level3/backgrounds/`). |
| `bg_l5a_sky` | 6 | Level 5 Hive Forge: opaque back layer (1920x1080, `assets/level5/backgrounds/`). |
| `bg_l5a_far` | 14 | Level 5 Hive Forge: far silhouettes, mostly transparent (1920x1080, `assets/level5/backgrounds/`). |
| `bg_l5a_mid` | 32 | Level 5 Hive Forge: mid structures, transparent centre (1920x1080, `assets/level5/backgrounds/`). |
| `bg_l5a_near` | 70 | Level 5 Hive Forge: sparse foreground at the top and bottom edges only (middle 60% clear) (1920x1080, `assets/level5/backgrounds/`). |
| `bg_l2b_far` | 6 | Level 2 Iron Lattice boss approach: far armoured dock wall (1920x1080). |
| `bg_l2b_mid` | 22 | Level 2 Iron Lattice boss approach: industrial bulkheads and gantries (1920x1080). |
| `bg_l2b_near` | 54 | Level 2 Iron Lattice boss approach: foreground pipes and cables (1920x1080). |
| `bg_l4a_sky` | 6 | Level 4 Cel Shock: opaque cel-shaded dusk sky in four hard bands with outlined sparkles (1920x1080). |
| `bg_l4a_far` | 16 | Level 4 Cel Shock: low-contrast rounded skyline silhouettes, transparent above the roofline (1920x1080). |
| `bg_l4a_mid` | 34 | Level 4 Cel Shock: chunky two-tone cel buildings behind the lane, dimmed hard so bullets stay readable (1920x1080). |
| `bg_l4a_near` | 72 | Level 4 Cel Shock: sparse dark rooftop edges confined to the top and bottom bands, middle 60% transparent (1920x1080). |
| `bg_layer_front` | 150, front | Optional foreground girders at the top and bottom edges only. Keep the middle 70% empty. |

- Any resolution with a 16:9 aspect works. 1920x1080 and 2560x1440 are both fine.
- If none of a level's layers have art, generated placeholder layers stand in. If
  some do, the missing layers are hidden: real art and placeholders never mix.
- Levels with no `backgrounds` list fall back to the stage's four default keys,
  `bg_layer_0`, `bg_layer_1`, `bg_layer_2` and `bg_layer_3`. Layer 3 is the
  foreground.

- Every layer must **tile seamlessly left to right**: the right edge continues into
  the left edge.
- The game stretches each layer to 1280x816 logical (48 px of overscan above and
  below for screen shake), so keep important detail out of the top and bottom 3%.
- Keep backgrounds darker and less saturated than anything you can collide with.
  The research notes (docs/SHMUP_RESEARCH.md, readability) explain why.

### HUD, fonts and draft cards

The level's `HudLayoutDef` (`LevelDef.hud`, level 1:
`data/ui/hud_neon_synthwave.tres`) names these keys and places the live widgets
over the frame art (score, chain, lives, sector, progress, boss bar, power bar,
upgrade chips, and the card regions). Each widget whose key is missing is drawn
procedurally.

| Key | Size (PNG) | Notes |
|---|---|---|
| `hud_frame` | 1920x1080 | Full-screen overlay with a transparent centre. Widgets sit on its panels. |
| `hud_power_bar` | 768x64 | Six empty slots in equal cells (`power_bar_art_slots`). Other bar lengths draw boxes. |
| `hud_power_slot_lit` | 128x64 | One cell, drawn over the cursor slot. |
| `hud_life_icon` | 32x32 | One spare life. |
| `hud_boss_bar_frame` | 1024x48 | Boss health frame; the layout's `boss_fill_area` marks the fill area. |
| `hud_boss_bar_fill` | 64x32 | Tiles horizontally inside the frame. |
| `font_score` | glyph sheet | Score, chain multiplier and banners. Needs `font_score_map.json` next to it: `{"cell": [w, h], "cols": n, "chars": "..."}`. |
| `font_multiplier` | glyph sheet | The chain count ("+12"). Needs `font_multiplier_map.json`. |
| `icon_<slot id>` | 64x64 | Power bar slot icons: `icon_speed`, `icon_missile`, `icon_double`, `icon_laser`, `icon_option`, `icon_shield`. |
| `card_common`, `card_uncommon`, `card_rare` | 256x384 | Draft card frame for each upgrade rarity. |
| `card_back` | 256x384 | Shown face down, then flipped over, when the cards are dealt. |
| `card_icon_<upgrade id>` | 96x96 | Card and HUD chip icon for each upgrade in `data/upgrades/`. |

## Checklist for a level or style folder

1. Provide `player_ship.png`, `option*.png`, the four `enemy_*` keys, both
   `boss_*` keys, `capsule*.png`, the seven `bullet_*` keys, and the level's
   background layers.
   - That's 19 keys plus backgrounds. Audition names from the table above count.
   - The protagonist keys come from the neon set in every level.
   - Effects, HUD, fonts and cards are optional per level: without them the
     procedural versions are drawn.
2. Every file faces right and has a transparent background (except the sky
   layer), and strips have equal frame widths.
3. Check it in game:
   - Level art: `film.bat -Autoplay -Seed 7 -Level level_1` (or
     `godot --path . -- --autoplay --seed=7 --level=level_1`).
   - A style folder: `-Skin <style>`, then press F3/F4 to compare.
   - Run once with `-Compat` as well. That's the renderer a laptop without Vulkan
     or D3D12 uses.
