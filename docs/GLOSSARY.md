# Glossary

The game's own terms, alphabetically, as the code and data define them. Each
entry names the file where the term lives; code and data are the source of truth
when this page disagrees with them.

**Alias** — An alternate file stem that an art set tries after the game key
itself, letting art keep its own naming. Aliases live in `src/skins/art_key_map.gd`
and shipped tables such as `data/art/level1_keys.tres`.

**Art key** — A stable name the game asks for (`player_ship`, `enemy_dart`,
`option`) that an art set resolves to a texture. `src/skins/skin_def.gd` tries the
key, then its aliases, then its fallback set; the declared keys are listed in
`docs/ASSET_CONTRACT.md`.

**Autopilot** — The deterministic bot pilot used for attract mode, `--autoplay`
filming and soak tests. `src/player/autopilot.gd` scores nine candidate moves per
tick from predicted bullet danger, enemy bodies and goals, using no gameplay RNG.

**Balance report** — The read-only headless tool that plays one sector over a
seed range with the Autopilot and prints clear rate, lives lost, clear time,
bosses defeated and peak enemies. It lives in `tools/balance_report.gd`, and
`docs/BALANCE.md` records its results for levels 1-5.

**Blood meter** — The compact crimson HUD readout of a run's cosmetic blood tally
in litres and gibs. `src/ui/blood_meter.gd` draws it from a `GoreStats` summary
(`src/run/gore_stats.gd`) and stays hidden until blood is spilled.

**Bonus stage** — The once-per-run 15-second medal rush offered to a human
player after a qualifying sector (no hits taken, or 10 medals), before the
draft. `src/run/bonus_stage_rules.gd` holds the rules and payout;
`src/run/run_arcade.gd` wires it into the run. Never offered after the final
sector or to the autopilot.

**Boss warning** — The telegraphed pause before the end-of-stage boss. It is the
`WARNING` phase of `src/stage/stage_director.gd`, lasts `StageDef.boss_warning_time`,
and raises the `boss_warning` signal in `src/core/event_bus.gd`.

**Charge shot** — Hold the charge binding (F, or the left trigger) for `HoldAction.HOLD_S`. Releasing after that fires `CombatKit.CHARGE_SHOTS` player shots in a small spread. `src/core/hold_action.gd`, wired by `src/combat/combat_kit.gd`.

**Codex (Fusion Codex)** — The full-screen title overlay that lists every fusion
recipe as a discovered or `???` card. `src/ui/codex_panel.gd` reads
`FusionLibrary.recipes()` and the run's `Profile` (`src/core/profile.gd`), so its
"n / total" header grows automatically when a recipe is added.

**Contract key** — A sprite key that the game asks for and the asset contract
promises art will supply; an undocumented one fails the art contract test. The
list lives in `docs/ASSET_CONTRACT.md` and is enforced by
`tests/skins/test_asset_contract.gd`.

**Continue** — The 10-second offer after the last life is lost: accepting
restores 3 lives, resets the score to the continue digit and replays the sector,
at most 3 times a run. Any continue makes the run unranked on the local board.
`src/run/continue_rules.gd`, wired by `src/run/run_arcade.gd`.

**Dash** — A short speed burst with a brief invulnerability window. Bound to C on the keyboard and the left shoulder on a pad. `src/combat/combat_feel.gd`.

**Daily Run** — An opt-in run whose seed is derived from the local date and which
grants one deterministic free upgrade, the daily gift. `src/core/run_options.gd`
builds the seed with FNV-1a and picks the gift; a Daily Run always plays at
pressure 0.

**Deck** — A starting power-bar layout chosen for a run, identified by
`RunState.deck_id` (default `classic`). The layout itself is a `PowerBarDef`
(`src/weapons/power_bar_def.gd`) such as `data/power_bar/classic.tres`.

**Difficulty** — The persistent Story / Easy / Normal / Hard setting in
`Settings`. Normal is the identity. Story and Easy are casual and unranked.
`src/core/difficulty_level.gd` holds the multipliers, and `DifficultyBridge`
applies them on top of Pew Pressure and dynamic difficulty.

**Essence** — The payload flavour a weapon contributes when it melts into the
Fusion Core. `src/weapons/fusion/essence_def.gd` defines each essence's payload
kind, numbers, colour, glyph and VFX, shipped under `data/fusion/essences/`.

**Extend** — An extra life earned from score: the first at 10,000 points, then
one every 30,000, at most 4 per run. `src/run/extend_rules.gd`; the run raises
`EventBus.extend_granted`.

**Fusion** — The weapon-mixing system where an absorbed gun's essence rides along
on every hit of the active gun. `docs/FUSION.md` is the design page, and the
runtime pieces live under `src/weapons/fusion/`.

**Fusion Core** — The pure state object that holds absorbed guns, infused
essences and the active recipe. `src/weapons/fusion/fusion_core.gd` owns it;
`fusion_slots` and `MAX_INFUSED` bound what it keeps.

**Fusion recipe** — A named combination of essences that ignites when the core
contains its ingredients as a multiset, bending payload knobs. `src/weapons/fusion/fusion_recipe_def.gd`
defines the fields, and recipes ship under `data/fusion/recipes/`.

**Graze** — Passing close enough to a grazeable enemy bullet to mark it once for
a small score award. `src/bullets/bullet_field.gd` marks the bullets in the
radius, and `src/core/score_keeper.gd` pays `GRAZE_POINTS` per graze.

**Level, stage and track** — A level is the playable entry (`LevelDef`,
`src/levels/level_def.gd`) that points at a stage and its art; a stage is the
wave-and-boss timeline (`StageDef`, `src/stage/stage_def.gd`); a track is the
optional full-length scrolling art and set-piece timeline (`LevelTrackDef`,
`src/stage/track/level_track_def.gd`). A level without a track falls back to tiled
parallax backgrounds.

**Medal chain** — The Raiden-style sequence where each collected medal pays the
next value and the last value repeats, while an uncollected medal leaving the
screen resets the chain. `src/pickups/medal_chain.gd` holds the `values` array and
the current `step`.

**Mid-boss** — An optional extra boss fought during a stage's wave phase without
ending the stage. `StageDef.mid_boss` and `mid_boss_time` in
`src/stage/stage_def.gd` schedule it, and `mid_boss_requested` in
`src/stage/stage_director.gd` fires it.

**Neon Storm** — The cosmetic ambient particle field, with a CPU MultiMesh
backend and an optional cloud-GPU compute backend. `src/gpu_fx/gpu_field.gd`
implements it, and it never feeds back into gameplay or determinism.

**Option** — A Gradius-style companion that repeats the ship's fire and trails or
orbits the ship. `src/player/option_trail.gd` owns their formations, history
trail and bullet-blocking behaviour.

**Parry** — A short window (Q, or right-stick click) that cancels the closest enemy bullet within reach. Bullets whose kind is `laser`, `energy` or `plasma` are reflected; every other kind is only cancelled. A miss locks the next press briefly. `src/combat/parry_window.gd`, wired by `src/combat/combat_kit.gd`.

**Pew Pressure (pressure)** — The opt-in difficulty ladder of eight cumulative
hostile rule patches. `src/core/run_options.gd` applies conditions 1..N from
`data/pressure/` and compounds their `score_mult`; pressure 0 leaves the rules
untouched.

**Power bar** — The Gradius power meter where capsules move a cursor and
activating buys the highlighted slot. `src/weapons/power_bar.gd` holds the pure
rules, and a `PowerBarDef` (`src/weapons/power_bar_def.gd`) supplies the ordered
slots, caps and exclusivity.

**Rank** — The rising difficulty scalar used for extra enemies and elite chance.
`src/core/game_world.gd` computes it per sector from the sector index and
power-bar investment times `rank_rate`, and `src/stage/stage_director.gd` turns it
into extra spawn members and elite odds.

**Sector** — One stage play of a run, followed by a draft and a branching route
choice, then a shop, boon or rest stop from the sector graph. `src/core/run_state.gd`
counts five sectors, stores the current index and rank bonus, and builds the
seeded route map.

**Side objective** — One of two seeded optional goals drawn each sector (for
example "Down 25 hostiles", "Collect 5 medals", "15 kills, no hit" or "Boss
down in 90s"). Claimed rewards are added to the score and listed on the results
screen. `src/run/side_objectives.gd`, wired by `src/run/run_arcade.gd`.

**Skin** — One art set: a `SkinDef` that resolves art keys to textures and can
fall back to another set. `src/skins/skin_def.gd` defines it, and
`src/skins/skin_library.gd` discovers the style folders selected with
`--skin=<style>`.

**Tutorial** — The optional training run on region 1 (`src/tutorial/`) plus the How to Play page and the first-time mechanic hints. Finishing, skipping or dismissing it sets `Profile.tutorial_seen` so it is not offered again. TRAINING on the title replays it.

**Type Pew** — The typing-only run mode selected with `--typepew` or the TYPE PEW
title row. `RunOptions.MODE_TYPING` (`"typing"`) in `src/core/run_options.gd`
selects it; it plays at pressure 0 and turns waves and boss phases into typing.

**Typing segment** — An authored stretch of a level or boss fight where the
player types words instead of flying. `src/typing/typing_segment_def.gd` defines
the trigger, timing, approach, word bank and live-word cap, and stages list
segments in `StageDef.typing_segments`.

**Weak point** — A boss part that cycles exposed and sealed (open 6 s, sealed
0.28 s, staggered); the boss core stays armoured until those parts are
destroyed. `src/boss/weak_point_model.gd`, driven by `src/boss/boss_pressure.gd`.
