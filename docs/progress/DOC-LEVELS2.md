# DOC-LEVELS2 progress

## Scope

Docs-only ticket. Changed `docs/LEVELS.md`, `BACKLOG.md` and this note. No code,
data, art or tests were touched.

## Done

- `docs/LEVELS.md` now matches the merged tree for every level background set,
  level 2's fallback and extras, the level 2 boss backdrop, level 3's own enemy
  keys, the wired smoke strip, stage 4 data hygiene and the stage 5 opening
  enemies.
- The "Open items" list was reduced to the two gaps that still exist: stage 3's
  authored (non-chronological) wave array and the empty `set_pieces` arrays on
  the level 3-5 tracks.
- `BACKLOG.md` index rows and the LVL-4 / LVL-5 detail status paragraphs now
  match main. Each detail section has a short "Done tonight" list.
- No GUT run was needed (docs-only ticket). Verification was `grep`, `ls`,
  `git diff` and a small read-only parser of `stage_5.tres`.

## Changed rows, old -> new

| File | Row / section | Old | New | Evidence |
|---|---|---|---|---|
| `docs/LEVELS.md` | How a level works / Art sets | Level 2 used the audition key map with no fallback; level 4/5 owned keys; "several level 3 blood enemies still borrow earlier keys" | Level 2 falls back to the neon set; levels 3-5 own their keys; only `hatch`/`walker` share `enemy_turret` | `data/art/hardsurface_pixel.tres` has `fallback = neon_synthwave`; `grep` of `data/enemies/*.tres` shows the 16 blood extras now use `enemy_<id>` |
| `docs/LEVELS.md` | Hit VFX strips table, `smoke_puff` users | `none (no flipbook references the key)` | `explode_medium`, `explode_boss` | `grep -l 'key": "smoke_puff"' data/vfx/defs/*.tres` returns exactly those two |
| `docs/LEVELS.md` | Hit VFX strips / `hit_flash` | Level 2 had neither the file nor a fallback | Level 2 draws its own `assets/level2/extras/hit_flash.png`; levels 3-5 use the neon fallback | `ls assets/level2/extras` lists `hit_flash.png`; WIRE-L2KEYS/ART-L2MISC progress notes |
| `docs/LEVELS.md` | Boss pose table, level 2 cores | `(unresolved)` for both cores | `6 x 53x53` | `ls assets/level2/extras` lists both cores; PNG header read gives 318x53 (six 53x53 frames) |
| `docs/LEVELS.md` | Boss phase poses / Cores | Level 2 cores draw placeholders; level 3 uses the fallback | Level 2 cores draw their own `assets/level2/extras` strips; level 3 summary unchanged | `assets/level2/extras/boss_{gatekeeper,dreadnought}_core.png`; `assets/level1/extras/boss_{clot_colossus,heart_of_the_vein}_core.png` |
| `docs/LEVELS.md` | Level 2 / Art | `no root_dir and no fallback` | `no root_dir`, `fallback = neon_synthwave` (FIX-L2KEYS) | `data/art/hardsurface_pixel.tres` |
| `docs/LEVELS.md` | Level 2 / Backgrounds | Generic `bg_layer_0/1/2` at 8/24/62; bespoke `bg_l2a_*` unwired; `bg_l2b_*` absent from `audition_keys` so boss set placeholder | `bg_l2a_sky/far/mid/near` at 8/18/34/62 with neutral-white tints (near alpha 0.95); `bg_l2b_*` aliases to `assets/level2/boss_bg/{far,mid,near}.png` at 6/22/54 | `data/levels/level_2.tres` layers, speeds and tints; `data/art/audition_keys.tres` aliases; `ls assets/level2/{backgrounds,boss_bg}` |
| `docs/LEVELS.md` | Level 2 / Bosses | Own core keys had no level 2 file and no fallback, so placeholders | Both cores draw their own six-frame strips from `assets/level2/extras` | `data/bosses/{gatekeeper,dreadnought}.tres`; `ls assets/level2/extras` |
| `docs/LEVELS.md` | Level 3 / Backgrounds | `bg_layer_0..2` at 8/24/62 via the neon fallback; bespoke `bg_l3a_*` not wired | `bg_l3a_sky/far/mid/near` at 6/14/30/68 with near-neutral tints (far/mid/near alpha 0.9/0.88/0.82) resolving to `assets/level3/backgrounds` | `data/levels/level_3.tres` layers, speeds and tints; `tests/levels/test_level3_backgrounds_wired.gd` |
| `docs/LEVELS.md` | Level 4 / Backgrounds | Generic fallback layers; "there is no `assets/level4/backgrounds/` folder" | `bg_l4a_sky/far/mid/near` at 6/16/34/72 with cooled far/mid tints and a near-white near layer, resolving to `assets/level4/backgrounds` (WIRE-L4BG) | `data/levels/level_4.tres` layers, speeds and tints; `ls assets/level4/backgrounds` |
| `docs/LEVELS.md` | Level 5 / Backgrounds | Generic fallback layers; "there is no `assets/level5/backgrounds/` folder" | `bg_l5a_sky/far/mid/near` at 6/14/32/70 with neutral-white tints (far/mid/near alpha 0.9/0.8/0.95) resolving to `assets/level5/backgrounds` (WIRE-L5BG) | `data/levels/level_5.tres` layers, speeds and tints; `ls assets/level5/backgrounds` |
| `docs/LEVELS.md` | Level 5 / Stage | Kept all 30 stage 2 waves and 19 stage 2 ids, interleaved with 34 biomech waves | Keeps stage 2's 30 wave times but `STG-L5OPEN` swaps the enemies, leaving only `weaver` (36.0 s) and `dart` (41.0 s) for the typing roster; forge stretch 54.8-139.6 s | Parser over `data/stages/stage_5.tres`: 64 waves, 0.8-139.6 s, stage 2 id waves only `(36.0, weaver)` and `(41.0, dart)`; `docs/progress/STG-L5OPEN.md` |
| `docs/LEVELS.md` | Level 5 / Enemies | `(34): the 19 stage 2 ids plus ...` (15 biomech ids) | `(17)`: 15 biomech ids plus `weaver` and `dart` | Same parser: 17 unique ids |
| `docs/LEVELS.md` | Defined but not in a stage / closing line | "every blood enemy (the five own-key and 16 borrowed-key ones)" | "all 21 blood enemy defs (each naming its own `enemy_<id>` key)" | `grep` of the 16 former borrowed defs shows `enemy_<id>`; stage 3 has 22 ids including stage 2's `weaver`, so 21 blood defs |
| `docs/LEVELS.md` | "Borrowed sprite keys" section | 16-row blood-enemy borrowed-key table | Renamed "Shared sprite keys"; only `hatch`/`walker` (`enemy_turret`), the variant defs and the unwired bosses are listed | `grep 'sprite_key' data/enemies/*.tres`: only `hatch`/`walker` (and variants) differ from `enemy_<id>`; all 16 blood extras now own keys |
| `docs/LEVELS.md` | Open items | Six bullets: stage 2 opening enemies, level 2 placeholders, level 2 boss backdrop keys, unused smoke, level 3 bespoke keys, stage 3/4 data hygiene | Two bullets: stage 3 wave order (DATA-HYG part 2 skipped) and empty track set pieces on levels 3-5 | `docs/progress/DATA-HYG.md`; `grep -c set_pieces` = 5 for level 1, 0 for levels 3-5; the other items are disproved by the files above |
| `docs/LEVELS.md` | How to add a level, step 4 | "Level 3 still borrows earlier enemy keys for the blood extras" | "Only the ground pair `hatch`/`walker` still shares `enemy_turret`" | Same enemy-key grep as above |
| `BACKLOG.md` | Index, LVL-4 status cell | `partial (...; the copied stage-2 opening enemies are still open)` | `partial (... all 15 enemies with their own keys, ... WIRE-L4BG ... DATA-HYG merged; only the track set pieces remain)` | `data/stages/stage_4.tres` first 30 slots all use toon ids; `data/enemies` own keys; `data/levels/level_4.tres` bespoke backgrounds |
| `BACKLOG.md` | Index, LVL-5 status cell | `partial (...; the copied stage-2 opening enemies are still open)` | `partial (... all 15 enemies with their own keys, ... STG-L5OPEN, ... WIRE-L5BG merged; only the track set pieces remain)` | Stage 5 parser above; `data/levels/level_5.tres` bespoke backgrounds |
| `BACKLOG.md` | LVL-4 detail status | Stand-in sprite keys, six sets D/E enemies unplaced, shared `boss_core_warden_core`, unwired `boss_bg`, no set pieces | All 15 toon enemies own keys, `HOOK-L4B` places the six D/E enemies, WIRE-11/POSE45 own hulls and cores, `WIRE-L4BG` parallax, `DATA-HYG` cleanup; only set pieces open | `docs/progress/{HOOK-L4B,DATA-HYG,WIRE-L4BG}.md`; `data/enemies/*.tres`; `data/levels/level_4.tres` |
| `BACKLOG.md` | LVL-5 detail status | Nine stage enemies with stand-ins, six D/E enemies unplaced, shared core, unwired `boss_bg`, copied stage 2 opening waves pinned by a test | All 15 biomech enemies own keys, `HOOK-L5B2` places the six D/E enemies, `STG-L5OPEN` replaces the copied openings (only `weaver`/`dart` remain), WIRE-11/POSE45 own hulls and cores, `WIRE-L5BG` parallax; only set pieces open | `docs/progress/{STG-L5OPEN,HOOK-L5B2,WIRE-L5BG}.md`; stage 5 parser; `data/levels/level_5.tres` |
| `BACKLOG.md` | LVL-4 / LVL-5 detail | No "Done tonight" list | Added: LVL-4 `WIRE-L4BG`, `HOOK-L4B`, `DATA-HYG`; LVL-5 `WIRE-L5BG`, `STG-L5OPEN`, `HOOK-L5B2` | These ticket names appear in the tree/progress notes |

## Checks run (no GUT tests)

Docs-only ticket, so no GUT file was run and no test counts are reported.

| Check | Command | Result |
|---|---|---|
| Only docs changed | `git diff --stat` | `BACKLOG.md` and `docs/LEVELS.md` only (this note is new) |
| History has no PR numbers | `git log --oneline -5` | Single squashed commit `02baa59 base ...`, so "Done tonight" uses ticket ids, not PR numbers |
| Background keys/speeds | `grep -E '^key = "bg_l[1-5][ab]_|^speed = ' data/levels/*.tres` | Level 2 8/18/34/62; level 3 6/14/30/68; level 4 6/16/34/72; level 5 6/14/32/70 |
| Smoke wiring | `grep -l 'key": "smoke_puff"' data/vfx/defs/*.tres` | `explode_medium.tres`, `explode_boss.tres` |
| Level 2 extras | `ls assets/level2/extras` | Both cores, `hit_flash.png`, `capsule.png`, `bullet_enemy_needle.png` |
| Stage 5 timeline | Read-only Python parse of `data/stages/stage_5.tres` | 64 waves, 0.8-139.6 s, 17 ids; stage 2 ids only `weaver` (36.0 s) and `dart` (41.0 s) |
| Blood own keys | `grep 'sprite_key' data/enemies/*.tres` | All 16 former borrowed blood extras now use `enemy_<id>` |
| Track set pieces | `grep -c set_pieces data/levels/tracks/*.tres` | Level 1 = 5, levels 3-5 = 0 |

## What is left

- Nothing in this ticket's scope.
- GitHub CI remains the full-suite gate (ubuntu + windows); it was not run here
  because this is a docs-only change.

## Assumptions

- `git log` only shows the squashed base commit, so no PR numbers were available
  for the "Done tonight" bullets.
- "Track set pieces" is reported as open because the level 3-5 track resources
  have empty `set_pieces` arrays and the LVL-4/5 backlog text already named that
  as the remaining scope.
