# DOC-LEVELS progress

## Done

Audited `docs/LEVELS.md` against `data/levels/level_1.tres` .. `level_5.tres`,
`data/art/*.tres`, `data/stages/`, `data/bosses/`, `data/music/`,
`assets/level*/backgrounds/`, `assets/level*/boss_bg/`,
`tests/skins/test_level2_boss_poses.gd`,
`tests/levels/test_level2_boss_backdrop.gd` and `docs/progress/WIRE-16.md` at
HEAD `46e6f28`. Only rows that were factually wrong or out of date were
changed; the document's structure, headings and tone are unchanged.

## Row changes (old -> new -> evidence)

| # | Location | Old text | New text | Evidence |
|---|---|---|---|---|
| 1 | `LevelDef` field table, `music`/`boss_music` row | "`MusicDef` cues in `data/music/` (boss theme is shared)" | "`MusicDef` cues in `data/music/`; each level has its own stage and boss cue" | Every level sets a distinct `boss_music`: `data/levels/level_1.tres` .. `level_5.tres` lines 69-71; `tests/levels/test_level_boss_music.gd` asserts five distinct boss loops. |
| 2 | Boss pose intro | "`level1_keys` maps one frame per pose (`loop_frames = 1`)." | "Both key maps hold one frame per pose (`loop_frames = 1`): `level1_keys` for levels 1 and 3-5, `audition_keys` for level 2's `boss_gatekeeper` and `boss_dreadnought`." | `data/art/audition_keys.tres:28-29,33-34` has 3-frame counts and `loop_frames = 1` for both; `data/art/level1_keys.tres` has the same pattern for its bosses. |
| 3 | Boss pose table, level 2 gatekeeper core | "`boss_core_warden_core` (unresolved)" | "`boss_gatekeeper_core` (unresolved)" | `data/bosses/gatekeeper.tres:101`; `find assets -iname 'boss_gatekeeper_core*'` only finds `assets/level1/extras/boss_gatekeeper_core.png`, outside the level 2 art folders. |
| 4 | Boss pose table, level 2 dreadnought core | "`boss_core_warden_core` (unresolved)" | "`boss_dreadnought_core` (unresolved)" | `data/bosses/dreadnought.tres:115`; no level 2 file, and `data/art/hardsurface_pixel.tres` has no fallback. |
| 5 | Boss pose table, level 3 clot core | "`boss_core_warden_core` (one-frame fallback)" | "`boss_clot_colossus_core` (6 x 53x53, via fallback)" | `data/bosses/clot_colossus.tres:82`; `data/art/level1_keys.tres:146` gives 6 frames; `assets/level1/extras/boss_clot_colossus_core.png` is 318x53; `data/art/blood_flesh.tres` falls back to `neon_synthwave`, whose search dirs include `assets/level1/extras`. |
| 6 | Boss pose table, level 3 heart core | "`boss_core_warden_core` (one-frame fallback)" | "`boss_heart_of_the_vein_core` (6 x 53x53, via fallback)" | `data/bosses/heart_of_the_vein.tres:111`; `data/art/level1_keys.tres:155` gives 6 frames; `assets/level1/extras/boss_heart_of_the_vein_core.png` is 318x53; same fallback chain. |
| 7 | Boss pose bullet "Level 2 resolves one frame, not three" | Claimed `audition_keys` lists neither boss and the 3-pose PNGs resolve as one frame | "Level 2 poses resolve." with the actual 3-frame / `loop_frames = 1` entries and the pose test | `data/art/audition_keys.tres:28-29,33-34`; `tests/skins/test_level2_boss_poses.gd` (`test_gatekeeper_resolves_three_pose_frames`, `test_dreadnought_resolves_three_pose_frames`, `test_level2_keys_match_level1_keys_for_l2_bosses`). |
| 8 | Boss pose bullet "Cores" | Claimed level 2/3 use the shared `boss_core_warden_core`; level 3 falls back to the one-frame `boss_final_core.png` | Level 2 names its own unresolved cores; level 3 resolves its own six-frame cores via the neon fallback; level 4/5 unchanged | Boss core keys listed above; `assets/level1/extras/*_core.png` are 318x53; `data/art/level1_keys.tres:146-155` lists the core frame counts. |
| 9 | Level 1 art-folder list | Did not list `ambient` or `boss_bg` | Adds `ambient`, `boss_bg` | `ls assets/level1` shows both folders. |
| 10 | Level 2 backgrounds/music/assets paragraph | "`bg_layer_0` (8), `bg_layer_1` (24), `bg_layer_2` (62). No `boss_backgrounds`, no HUD. Music `stage_hardsurface_pixel`... `assets/level2/` is a flat set..." | Documents the audition-resolved `bg_layer_*` art, unwired `bg_l2a_*`, the declared `bg_l2b_*` boss layers, stage music, boss music and the new `ambient/`, `backgrounds/`, `boss_bg/` folders | `data/levels/level_2.tres:36,43,50,67`; `data/art/audition_keys.tres` aliases `bg_layer_0/1/2` to `bg_layer_far/mid/near` but has no `bg_l2b_*`; `assets/auditions/hardsurface_pixel/bg_layer_*.png` exist; `assets/level2/backgrounds/bg_l2a_*` exist; `assets/level2/backgrounds/NOTES.md:40-42` says wiring is a later ticket; `data/music/boss_hardsurface_pixel.tres:9,13`; `ls assets/level2` shows `ambient`, `backgrounds`, `boss_bg`. |
| 11 | Level 2 bosses paragraph | "both hull PNGs are three-pose strips, but this level's key map resolves each as one frame and its shared core is a placeholder" | Pose strips resolve one frame per phase; own core keys are placeholders because there is no fallback | Same evidence as rows 3, 4 and 7. |
| 12 | Level 3 backgrounds/music paragraph | "`bg_layer_0..2` at 8/24/62. ... Music reuses `stage_hardsurface_pixel` ("Iron Lattice"); no HUD." | Documents the neon-fallback `bg_layer_*` art, unwired `bg_l3a_*`, `stage_blood_flesh` / `boss_blood_flesh` cues and no HUD | `data/levels/level_3.tres:10,12,69-70`; `data/music/stage_blood_flesh.tres:9,12`; `data/music/boss_blood_flesh.tres:9,12`; `assets/level3/backgrounds/NOTES.md:46-58` says wiring is a later ticket. |
| 13 | Level 3 wave paragraph | "29 of the 30 swap the enemy for a blood one; the only stage 2 id left is `weaver` (25.0 s...)" | "every slot uses a different enemy; `weaver` is the only stage 2 id left, now in the 25.0 s slot" | Parsing stage 2 vs stage 3 waves shows 30/30 same-slot enemies differ, with `weaver` at 25.0 s replacing stage 2's `spinner`. |
| 14 | Level 3 wave paragraph line reference | `stage_director.gd:162` | `stage_director.gd:167` | `grep -n out.sort_custom src/stage/stage_director.gd` returns 167. |
| 15 | Level 3 art-folder list | Did not list `ambient` or `backgrounds` | Adds `ambient/`, `backgrounds/` | `ls assets/level3`. |
| 16 | Level 4 backgrounds paragraph | "`bg_layer_0..2` at 8/24/62 as the no-track fallback." | Adds "resolving through the neon fallback chain (there is no `assets/level4/backgrounds/` folder)" | `ls -d assets/level4/backgrounds` fails; `data/art/level1_keys.tres` has no `bg_layer_*` aliases and `data/art/toon_cel.tres` falls back to `neon_synthwave`; the neon audition has `bg_layer_*.png`. |
| 17 | Level 4 stage paragraph | "every enemy is a toon one; 24 toon waves run from 55 s to 145 s" | "a toon enemy in every slot; 24 extra waves run from 55 s to 145 s (21 toon plus the three stage 2 ids kept for the typing roster)" | Parsing stage 4 shows 30 toon waves in the first 30 and 24 extra waves, of which `dart`, `weaver` and `spinner` are stage 2 ids. |
| 18 | Level 4 art-folder list | Did not list `ambient`/`setpieces` | Adds `ambient/`, `setpieces/` | `ls assets/level4`. |
| 19 | Level 5 backgrounds paragraph | "`bg_layer_0..2` at 8/24/62 as the no-track fallback." | Adds "resolving through the neon fallback chain (there is no `assets/level5/backgrounds/` folder)" | `ls -d assets/level5/backgrounds` fails; `assets/auditions/neon_synthwave/bg_layer_*.png` exist; `data/art/biomech.tres` falls back to `neon_synthwave`. |
| 20 | Level 5 art-folder list | Did not list `ambient`/`setpieces` | Adds `ambient/`, `setpieces/` | `ls assets/level5`. |
| 21 | "Defined but not in a stage" enemies | Listed only `brood_pod`, `scatterling`, `sower` | Adds the 12 unused variant defs and notes that unit tests cover them | Stage-wave parse leaves 15 enemy defs unreferenced: the three plus `bomber_heavy`, `dart_swarm`, `forge_drone_elite`, `hornet_elite`, `ink_blot_elite`, `lancer_elite`, `plasma_cell_elite`, `rubber_drone_swarm`, `slag_spitter_heavy`, `sniper_elite`, `swarmling_pack`, `vein_crawler_heavy`; each is named in `tests/enemies/test_enemy_variants_*.gd`. |
| 22 | "Unwired bosses" bullet | "All except `overseer` name the shared `boss_core_warden_core`" | Each unwired boss except `twin_lattice` names its own core; `twin_lattice` keeps `boss_core_warden_core` | `core_sprite_key` in `data/bosses/aneurysm.tres:68`, `hive_mother.tres:84`, `leech_queen.tres:82`, `overseer.tres:119`, `plaque_titan.tres:68`, `seraph_engine.tres:101`, `twin_lattice.tres:89`. |
| 23 | Open items "Level 2 boss art" | Claimed pose strips resolve as one frame and listed `boss_core_warden_core` as a placeholder | "Level 2 placeholder art." keeps pose strips resolving and lists the real unresolved keys (`boss_gatekeeper_core`, `boss_dreadnought_core`, `hit_flash`, `capsule`, `bullet_enemy_needle`) | Same evidence as rows 3, 4 and 7; `ls assets/level2` and `assets/auditions/hardsurface_pixel` have no capsule / needle / hit_flash files. |
| 24 | Open items, new "Level 2 boss backdrop keys" | (no row; the document previously said level 2 had no boss backdrops) | Documents that `bg_l2b_*` is declared but unresolved at runtime because `audition_keys` lacks the aliases; `level1_keys` has them and the test uses that map | `data/levels/level_2.tres:36-50,67`; `data/art/audition_keys.tres` has no `bg_l2b_*`; `data/art/level1_keys.tres:11-13`; `tests/levels/test_level2_boss_backdrop.gd:12,66-84`; `docs/progress/WIRE-16.md` "What is left" says `audition_keys.tres` needs matching aliases in a follow-up. |
| 25 | Open items "Level 3 shared core" | Claimed both staged bosses use `boss_core_warden_core` and the one-frame `boss_final_core.png` | Removed; the level 3 cores now resolve to their own six-frame strips | Same evidence as rows 5 and 6. |

## Verification run

This is a docs-only ticket, so no GUT suite was run, per the ticket
("you do NOT need to run GUT at all"). Every claim was checked with read-only
commands against the repo at HEAD `46e6f28`:

- `git log --oneline -40` and `git status --short`
- `cat data/levels/level_1.tres` .. `level_5.tres`
- `cat data/art/audition_keys.tres` and `data/art/level1_keys.tres`
- `cat data/art/{neon_synthwave,hardsurface_pixel,blood_flesh,toon_cel,biomech}.tres`
- `cat data/music/*.tres`, `data/vfx/tints/*.tres`
- `ls`/`find` on `assets/level{1,2,3,4,5}`, `assets/level*/backgrounds`,
  `assets/level*/boss_bg`, `assets/level*/track`, `assets/auditions/*`
- Python PNG header reads for boss hull/core sizes and a wave-parser over
  `data/stages/stage_*.tres` for wave counts, enemy sets and per-slot swaps
- `cat assets/level{2,3}/backgrounds/NOTES.md`,
  `tests/skins/test_level2_boss_poses.gd`,
  `tests/levels/test_level2_boss_backdrop.gd`, `docs/progress/WIRE-16.md`
- `diff` review of the final `docs/LEVELS.md` change

No `tests/` file, `.tres`, `.gd`, asset or data file was modified. GUT/CI
(`AC-099`) remains the CI gate.

## Left / assumptions

- Nothing is left for DOC-LEVELS.
- Docs-only: no code, data, test or asset edit, and no GUT run.
- Assumption: `SkinDef` runtime resolution is authoritative for the
  placeholder statements. `ParallaxBackdrop` resolves `BackgroundLayerDef.key`
  through the active level art set; if no layer in the list resolves, it uses
  the generated placeholder layers. That is why level 2's `bg_l2b_*` boss set
  is described as runtime placeholders even though
  `tests/levels/test_level2_boss_backdrop.gd` proves the keys resolve through
  `level1_keys`.
- Assumption: the variant enemy defs belong under "Defined but not in a stage"
  because no `StageDef`, `death_spawn` or `spawn_id` references them; their
  `EnemyDef.variants` data is editor/bundled-scene metadata, not a runtime
  spawn path.
