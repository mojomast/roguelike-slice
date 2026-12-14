# Adding content to Shotty Pew Pew 2

This is the contributor recipe for every kind of content that is data, not code.
The game reads content from `data/`; most additions are one new `.tres` file
(plus, for a weapon, the upgrade card that grants it). If a recipe needs a new
rule key, a new `WeaponDef.Kind`, or a new component, stop: that is a code
ticket that owns the shared file, not a content change.

Before you start:

- Read `src/upgrades/rule_set.gd` for the rule keys and their types.
- Read `src/levels/level_def.gd` and `src/skins/skin_def.gd` if your content is
  reached through a level or art set.
- Run the whole suite with `timeout 900 tools/run_tests.sh`. A new `.tres` that
  does not load, an id that collides, or a missing VFX/art key fails the suite.
- Existing tests are read-only. Do not edit, skip or weaken a test to fit new
  content. If a shipped test blocks you, write a progress note and get a ticket;
  do not change the test.

## Common rules

- **Ids are `StringName`s and are unique per folder.** They must be snake_case:
  `^[a-z][a-z0-9_]*$`. `tests/core/test_data_ids_lint.gd` checks
  `data/enemies`, `data/bosses`, `data/upgrades`, `data/modifiers`,
  `data/fusion/essences`, `data/fusion/recipes`, `data/weapons` and
  `data/pressure`.
- **Every `.tres` under `data/` must load headless.** The same lint test walks
  the tree and calls `load()` on every file.
- **No gameplay code.** Values live in exported fields. Do not add a `randi()`
  call or a hard-coded PNG path.
- **Name existing resources by path.** A new enemy can reuse
  `data/patterns/weaver_aimed.tres`, a new weapon can reuse a shipped pattern,
  and a new stage can reuse `data/enemies/dart.tres`.
- **Commit `.uid` files** Godot creates for new `.gd` files, and never commit
  `.godot/` or `test_results/`.
- **Run the full suite before handing off.** Focused runs are fine while
  iterating, but the whole suite is the contract.

Useful focused commands while iterating:

```sh
timeout 600 tools/run_tests.sh -gselect=test_enemy_factory.gd
timeout 600 tools/run_tests.sh -gselect=test_upgrade_registry.gd
timeout 900 tools/run_tests.sh
```

On Windows use `tools\run_tests.bat -gselect=test_enemy_factory.gd` or
`powershell -ExecutionPolicy Bypass -File tools\run_tests.ps1 -gselect=test_enemy_factory.gd`.

---

## 1. A new enemy

### Files

- Create `data/enemies/<id>.tres` (script `res://src/enemies/enemy_def.gd`).
- Optional: create `data/patterns/<id>.tres` (script
  `res://src/bullets/pattern_def.gd`) if the enemy needs a new volley shape.
  Reuse a shipped pattern such as `data/patterns/weaver_aimed.tres` when you
  can.
- Add the sprite key to the Sprite keys table in `docs/ASSET_CONTRACT.md`. The
  art worker renders the PNG under `assets/level1/` (or the level's own
  `assets/level<N>/`); code workers do not touch those folders.
- If the sprite uses a custom filename or frame layout, add the alias/frame
  counts to the level key map, for example `data/art/level1_keys.tres`.

`data/enemies/dart.tres` is the minimal example: an id, display name, size, and
one `MoveDef` (`kind = 1`, `SINE`, velocity `(-290, 0)`, amplitude 26, frequency
1.4). `data/enemies/weaver.tres` adds a pattern, `fire_interval`,
`fire_delay`, and `telegraph`; `data/enemies/shieldbearer.tres` adds
`front_shield_arc`.

### `EnemyDef` fields that matter

| Field | Type / default | What it does |
|---|---|---|
| `id` | `StringName` | Unique snake_case id. |
| `display_name` | `String` | Name shown in tests/tools. |
| `sprite_key` | `String`, default `"enemy_dart"` | Art key. Must be documented in `docs/ASSET_CONTRACT.md`; always set it explicitly. |
| `size` | `Vector2`, default `(40, 28)` | Logical size used by placeholder art. |
| `tint` | `Color`, default white | Multiplies the sprite. |
| `flip` | `bool`, default `true` | Art faces right; enemies fly left and are mirrored. |
| `hp` | `float`, default `1.0` | Health. Keep above 0. |
| `hitbox_radius` | `float`, default `14.0` | Circle used for player shots. Keep smaller than the sprite. |
| `points` | `int`, default `100` | Score on kill. |
| `move` | `MoveDef` | Required for sensible movement. |
| `patterns` | `Array[PatternDef]` | Volleys the emitter fires. Empty means a contact/passive enemy. |
| `death_pattern` | `PatternDef` | Optional one-shot volley on death. |
| `death_spawn` / `death_spawn_count` / `death_spawn_spread` | `EnemyDef` / `int` / `float` | Optional children released on death. `count = 0` means none; `spread` is the vertical fan in px. |
| `fire_interval` / `fire_delay` / `telegraph` | `float` | Seconds between volleys, delay before the first, and warning time before firing. Use non-negative values. |
| `drop` | `DropTable` | Optional capsule/medal drop. |
| `spawn_id` / `spawn_interval` / `spawn_max` | `StringName` / `float` / `int` | Spawner behaviour. `spawn_interval = 0` uses the default; `spawn_max = 0` means uncapped. |
| `death_vfx` / `hit_vfx` | `StringName` | VFX ids. Defaults are `explode_small` and `hit_spark`; both must exist. |
| `front_shield_arc` | `float`, default `0.0` | Total front arc in degrees that absorbs shots. `0` means no shield. |
| `front_shield_spark` | `StringName` | Effect where a shielded shot is absorbed. |
| `hit_flash` | `float` in `[0, 1]` | How white the sprite flashes on a hit. |
| `scene` | `PackedScene` | Optional hand-built scene instead of the composed factory entity. |

If `scene` is set, its root must be an `Entity` with the usual components;
otherwise leave it null so `EnemyFactory` composes the entity from the fields.

### `MoveDef`

`kind` is the movement recipe:

| Value | Kind | Behaviour |
|---|---|---|
| 0 | `LINEAR` | Constant `velocity`. |
| 1 | `SINE` | Constant `velocity.x` plus a vertical sine using `amplitude` and `frequency`. |
| 2 | `HOMING_Y` | Drifts left while steering y toward the player at `homing_rate`. |
| 3 | `STOP_AND_GO` | Flies to `stop_x`, holds for `hold_time`, then uses `exit_velocity`. |
| 4 | `SCROLL` | Rides the terrain at the stage scroll speed (turrets). |
| 5 | `HOVER` | Flies to `stop_x` and hovers in a slow figure-eight (bosses). |
| 6 | `DASH` | Flies to `stop_x`, waits `dash_delay`, then charges at `dash_speed`. |

Other fields: `velocity` (px/s, default `(-220, 0)`), `amplitude` (px, default
60), `frequency` (Hz, default 1.2), `homing_rate` (default 1.5), `stop_x` (px,
default 900), `hold_time` (seconds, default 2), `exit_velocity` (default
`(-260, 0)`), `dash_speed` (px/s, default 700), `dash_delay` (seconds, default
0.6). Enemies usually move right-to-left, so x velocity is normally negative.

### `PatternDef`

`shape` is `SINGLE` (0), `FAN` (1), `RING` (2) or `RANDOM_SPREAD` (3). Angles
are degrees with 0 = right, 180 = left and 90 = down.

Fields: `id`, `bullet` (a `BulletDef` from `data/bullets/`), `shape`, `count`
(>= 1), `spread_deg` (total arc for FAN/RANDOM_SPREAD), `speed` (px/s),
`speed_step` (extra px/s per bullet index), `angle_deg` (base heading),
`aimed` (aim at the player instead of `angle_deg`), `spin_deg` (added after each
volley), `bursts` (>= 1), `burst_gap` (seconds), `offset` (px), `rank_count`
(extra bullets per rank), `rank_speed` (speed multiplier per rank).

### `DropTable`

`chance` and `medal_chance` are in `[0, 1]`; `pickups` is an array of pickup
ids such as `capsule`, and `weights` is a parallel array (a missing weight
defaults to 1.0). `chance = 0` means nothing drops.

### Tests that catch mistakes

- `tests/core/test_data_ids_lint.gd::test_ids_are_unique_within_each_data_dir`
  fails on a duplicate or non-snake_case id.
- `tests/core/test_data_ids_lint.gd::test_no_resource_in_data_fails_to_load`
  fails on a malformed `.tres`.
- `tests/enemies/test_enemy_factory.gd::test_every_enemy_def_builds_a_composed_entity`
  builds every shipped def and checks health, hitbox, mover and emitter.
- `tests/enemies/test_enemy_factory.gd::test_enemy_vfx_ids_exist` fails if
  `death_vfx`/`hit_vfx` are not real VFX ids.
- `tests/skins/test_asset_contract.gd::test_contract_lists_every_key_in_use`
  fails if `sprite_key` is not documented in `docs/ASSET_CONTRACT.md`.
- Level art tests such as
  `tests/enemies/test_level4_enemy_keys.gd::test_level4_enemies_use_their_own_keys`
  and
  `tests/enemies/test_level5_enemy_keys.gd::test_level5_enemy_keys_resolve_in_level_dir`
  are the model for a new level's art-key lint.

### Gotchas

- `sprite_key` defaults to `enemy_dart`; forgetting it silently gives the enemy
  the wrong art. Set it every time.
- A new sprite key that is not in `docs/ASSET_CONTRACT.md` fails the asset
  contract test even if the PNG exists.
- The VFX ids must exist under `data/vfx/defs/`; the factory test checks them.
- `front_shield_arc` is a **total** arc in degrees, centred on the enemy's
  facing direction (left). `0` is off.
- Parked shooters on the same lane within three seconds are rejected by the
  stage lint tests when they are used in stages 2-5.

---

## 2. A new upgrade

### Files

- Create `data/upgrades/<id>.tres` (script
  `res://src/upgrades/upgrade_def.gd`).
- Add a card icon alias to `data/art/level1_keys.tres`, for example
  `"card_icon_<id>": PackedStringArray("mut_<existing icon>")`. Reuse a shipped
  `mut_*` PNG instead of asking an artist for a new file.
- If the card grants a weapon, also add the weapon (section 5).

`data/upgrades/hot_wire.tres` is the example: rarity 2 (Rare), glyph `HW`, tag
`power`, and effects `{"cursor_keep": true, "graze_cursor_every": 8,
"hitbox_mult": 1.15}`. `data/upgrades/ripple_laser.tres` is the weapon-card
example: tag `weapon` and `{"laser_weapon": "ripple"}`.

### `UpgradeDef` fields

| Field | Type / default | Notes |
|---|---|---|
| `id` | `StringName` | Unique snake_case id. |
| `display_name` | `String` | Card title. |
| `description` | multiline `String` | Non-empty; explain both the benefit and the cost. |
| `rarity` | `0` Common, `1` Uncommon, `2` Rare | Weights are 6, 3 and 1. |
| `color` | `Color` | Card accent. |
| `glyph` | `String`, default `"?"` | 1-3 characters drawn on the card and HUD chip. |
| `stackable` | `bool`, default `false` | A non-stackable card is offered only once per run. |
| `tags` | `PackedStringArray` | `weapon` marks a card that rewires a power-bar weapon; `power` is used by power-up cards. |
| `effects` | `Dictionary` | Rule key to value. Keys must be in `RuleSet.DEFAULTS`. |

`RuleSet.apply()` uses the type of the current value:

- `bool`: OR (`current or delta`).
- `String`: replace.
- `float`: add, except keys in `RuleSet.MULTIPLY_KEYS`, which multiply.
- `int`: add, truncating any float delta.

`RuleSet.MULTIPLY_KEYS` is exactly `damage_mult`, `fire_rate_mult`,
`laser_width_mult`, `hitbox_mult`, `score_mult`, `rank_rate`,
`bullet_speed_mult`, `fusion_potency`, `typing_chip_mult`.

The keys are grouped in `src/upgrades/rule_set.gd`: power-bar/cursor keys,
options, weapon wiring (`shot_weapon`, `double_weapon`, `laser_weapon`,
`missile_weapon`), fusion, spin-up, ship, scoring, difficulty and typing. Read
`RuleSet.DEFAULTS` for the authoritative list and starting values. An unknown
key logs `push_error` and is ignored, which the registry test catches.

### Tests that catch mistakes

- `tests/upgrades/test_upgrade_registry.gd::test_loads_all_upgrades_with_valid_rule_keys`
  fails on an empty description or an unknown rule key.
- `tests/upgrades/test_upgrade_registry.gd::test_offer_is_unique_and_skips_owned_non_stackables`
  checks distinct offers and non-stackable ownership.
- `tests/upgrades/test_upgrade_registry.gd::test_require_tag_guarantees_one_card`
  checks `weapon`/tag guarantees.
- `tests/upgrades/test_upgrades_b11.gd::test_new_cards_load_and_validate`
  and
  `tests/upgrades/test_upgrades_b11.gd::test_new_cards_are_draftable` are the model for a card-specific
  contract.
- `tests/core/test_data_ids_lint.gd::test_ids_are_unique_within_each_data_dir`
  fails on a duplicate or bad id.
- `tests/skins/test_asset_contract.gd::test_contract_lists_every_key_in_use`
  expects the `card_icon_<id>` family to be documented in
  `docs/ASSET_CONTRACT.md`.

### Gotchas

- A new upgrade changes the autopilot's draft pool. The seeded sim guards count
  on the bot still clearing the slice:
  `tests/sim/test_run_sim.gd::test_autopilot_wins_a_full_run_with_a_weapon_draft`,
  `tests/sim/test_level1_autopilot.gd::test_level1_seeds_0_to_7_survive_the_stage`
  and the equivalent level tests. Never weaken those tests to fit a card; tune
  the card or take a data ticket.
- `stackable` defaults to false. A run will not see the card twice.
- A card with tag `weapon` joins the seeded weapon draft. Some cards deliberately
  omit it (see `data/upgrades/splat_shotgun.tres` and
  `tests/weapons/test_splat_shotgun.gd`), so choose the tag on purpose.
- The icon alias is optional only in the sense that a missing alias falls back
  to placeholder art. Existing weapon-card tests assert the alias, so add it.

---

## 3. A new run modifier

### Files

- Create `data/modifiers/<id>.tres` (script `res://src/run/modifier_def.gd`).
- Nothing else. `ModifierDef.load_all()` reads the folder; `RunState`/the route
  map assigns modifiers and `RunController.rules_with_modifier()` applies them.

`data/modifiers/frenzy.tres` is the example: id `frenzy`, score x1.3, and
effects `{"fire_rate_mult": 1.15, "bullet_speed_mult": 1.12, "score_mult":
1.3}`. Its description follows the UI style `"Faster fire on both sides  ·
Score x1.3"`.

### `ModifierDef` fields

| Field | Type / default | Notes |
|---|---|---|
| `id` | `StringName` | Unique snake_case id. |
| `display_name` | `String` | Non-empty route-card title. |
| `description` | multiline `String` | Non-empty; newer modifiers use `Effect  ·  Score xN`. |
| `color` | `Color`, default light blue | Card accent; alpha must be visible. |
| `effects` | `Dictionary` | Rule keys from `RuleSet.DEFAULTS`, same add/multiply/OR/replace semantics as upgrades. |

Assignment is data-driven: `FIRST_MODIFIER_COLUMN = 1` means sector 1 never
gets one (columns are 0-based), `ASSIGN_CHANCE = 0.5`, and assignment uses a
child RNG derived from the run seed so map/draft streams stay identical. A
modifier is a one-sector patch; it never persists on the run.

### Tests that catch mistakes

- `tests/run/test_sector_modifiers.gd::test_modifier_defs_load_and_validate`
  checks ids, names, descriptions, uniqueness and rule keys.
- `tests/run/test_sector_modifiers.gd::test_modifier_effects_stack_on_sector_rules`
  checks the patch is a copy and follows `RuleSet` semantics.
- `tests/run/test_sector_modifiers.gd::test_modifier_choice_is_seeded_and_optional`
  checks deterministic assignment, no sector-1 modifiers and roughly half the
  eligible routes carrying one.
- `tests/run/test_modifiers_l45.gd::test_new_modifiers_use_only_known_rule_keys`
  and
  `tests/run/test_modifiers_l45.gd::test_new_modifiers_have_text_and_colour` are the model for a
  modifier-specific contract.
- `tests/core/test_data_ids_lint.gd::test_ids_are_unique_within_each_data_dir`
  catches duplicate ids.

### Gotchas

- A modifier should pair a real benefit with a real cost (the level 4/5 tests
  assert both) and describe its score multiplier in the same `Score xN` style.
- Adding modifiers changes which one is drawn for a given seed, but not the
  route map itself; the test suite checks the map signature is unchanged.
- Do not add a modifier that needs a new rule key. That needs a code ticket
  owning `src/upgrades/rule_set.gd` and the system that reads the key.

---

## 4. A new fusion recipe

### Files

- Create `data/fusion/recipes/<id>.tres` (script
  `res://src/weapons/fusion/fusion_recipe_def.gd`).
- Reuse an existing essence under `data/fusion/essences/` (`arc`, `beam`,
  `blast`, `kinetic`, `pierce`, `split`, `wave`). A new essence is a separate
  content change with its own VFX and payload work.

`data/fusion/recipes/solar_flare.tres` is the example: requires `beam` and
`blast`, `potency_mult = 1.0`, `fire_rate_mult = 1.0`, `recursion = 0`,
`proc_gap_mult = 0.6`, `bonus_essences = ["blast"]`, and the default aura and
ignite VFX.

### `FusionRecipeDef` fields

| Field | Type / default | Notes |
|---|---|---|
| `id` | `StringName` | Unique snake_case id. |
| `display_name` | `String` | Shown in the codex, usually uppercase. |
| `tagline` | `String` | Short flavour line; keep it non-empty. |
| `requires` | `PackedStringArray` | Essence ids that must all be present. Repeat an id to need two copies. At least two entries. |
| `color` | `Color` | Codex accent. |
| `potency_mult` | `float`, default `1.0` | Payload damage multiplier. |
| `fire_rate_mult` | `float`, default `1.0` | Active gun cooldown divides by it. |
| `recursion` | `int`, default `0` | Extra payload-triggers-payload levels. Non-negative. |
| `proc_gap_mult` | `float`, default `1.0` | Scales the per-enemy proc gap; below 1 procs more often. |
| `bonus_essences` | `PackedStringArray` | Extra payload essences. Must be real ids. |
| `overload` | `bool`, default `false` | Deliberately broken recipes get the loud banner/feedback. |
| `priority` | `int`, default `0` | Breaks ties between equally specific recipes; higher wins. |
| `aura_vfx` / `ignite_vfx` | `StringName` | Must be real VFX ids (defaults `fusion_aura` and `fusion_ignite`). |

Resolution is in `FusionLibrary.resolve()`: a recipe needs at least two
essences; the most specific `requires` match wins; among equally specific
matches, the recipe that uses the held gun's essence (`essences[0]`) wins;
`priority` then id ordering make the result stable.

### Tests that catch mistakes

- `tests/weapons/test_fusion.gd::test_recipes_name_real_essences_and_vfx`
  checks at least two essences, real essence ids, real VFX ids and at least one
  overload recipe.
- `tests/weapons/test_fusion.gd::test_most_specific_recipe_wins` and
  `tests/weapons/test_fusion.gd::test_ties_go_to_the_recipe_that_uses_the_held_gun` guard resolution.
- `tests/weapons/test_fusion_new_recipes.gd::test_new_recipes_use_known_essences_and_unique_combos`
  is the pair-uniqueness guard: the sorted multiset in `requires` must not
  match any other recipe.
- `tests/weapons/test_fusion_new_recipes.gd::test_new_recipes_ignite_when_ingredients_present`
  checks the pair resolves in both orders.
- `tests/core/test_data_ids_lint.gd::test_fusion_recipes_reference_existing_essences`
  checks `requires` and `bonus_essences`.
- `tests/ui/test_run_options.gd::test_codex_fits_every_recipe_on_screen` checks
  the codex still fits every recipe.

### Gotchas

- **Essence pairs are unique.** `data/fusion/recipes/` may not contain two
  recipes with the same sorted `requires` multiset. Pick a combination nobody
  has claimed. `bonus_essences` do not count toward uniqueness.
- **The codex capacity adapts.** `src/ui/codex_panel.gd` computes rows from
  `FusionLibrary.recipes().size()` and `COLUMNS`, so a new recipe reflows the
  grid instead of overflowing. The test above is the guard; do not hard-code a
  row count.
- Adding a more specific recipe can change which name an existing essence set
  resolves to. Run the whole fusion test set, not just your new file.
- `requires` is a multiset: `["kinetic", "kinetic"]` is a valid way to ask for
  two kinetic essences and is distinct from `["kinetic"]` plus something else.

---

## 5. A new weapon

### Files

- Create `data/weapons/<id>.tres` (script `res://src/weapons/weapon_def.gd`).
- Create the upgrade card that grants it, `data/upgrades/<card_id>.tres`, with
  one of the existing weapon rules: `shot_weapon`, `double_weapon`,
  `laser_weapon` or `missile_weapon`. A new rule key is a code change.
- Add `"card_icon_<card_id>"` to `data/art/level1_keys.tres`, reusing a shipped
  `mut_*` PNG.
- If the weapon needs a projectile shape, create or reuse a `PatternDef` under
  `data/patterns/` and point `pattern` at it.

`data/weapons/ripple.tres` is the example: `kind = 5` (`RIPPLE`), cooldown 0.32,
damage 4.0, `ripple_speed = 460.0`, `ripple_start_radius = 20.0`,
`ripple_growth = 0.95`, `ripple_lifetime = 1.6`, the `ripple_*` VFX ids, and
essence `wave`. `data/upgrades/ripple_laser.tres` is its card: tag `weapon`,
effects `{"laser_weapon": "ripple"}`.

### `WeaponDef` fields

| Field | Type / default | Notes |
|---|---|---|
| `id` | `StringName` | Unique snake_case id. |
| `display_name` | `String` | HUD/tool name. |
| `kind` | `0` PROJECTILE, `1` BEAM, `2` RAIL, `3` CHAIN, `4` MISSILE, `5` RIPPLE | Picks the firing behaviour. |
| `pattern` | `PatternDef` | Required for PROJECTILE; may be null for the other kinds. |
| `cooldown` | `float`, default `0.12` | Seconds between shots. |
| `damage` | `float`, default `1.0` | Per hit, or per second for BEAM. |
| `max_range` / `width` | `float` | Beam/rail reach and thickness. |
| `chain_hops` / `chain_range` | `int` / `float` | CHAIN hops and hop distance. |
| `missile_speed` / `missile_turn` / `missile_lifetime` / `missile_blast_radius` | `float` | MISSILE steering, life and blast. |
| `options_fire` | `bool`, default `true` | Options copy this weapon. |
| `essence` | `StringName`, default `kinetic` | Must be an id in `data/fusion/essences/`. |
| `ripple_speed` / `ripple_start_radius` / `ripple_growth` / `ripple_lifetime` | `float` | RIPPLE ring motion and life. |
| `charge_time` / `charge_damage_mult` / `charge_pattern_mult` / `charge_spread_deg` | `float` / `float` / `int` / `float` | Charge shot. `charge_time = 0` is old auto-fire. |
| `muzzle_vfx` / `beam_vfx` / `impact_vfx` / `trail_vfx` / `charge_vfx` | `StringName` | Empty means none; non-empty ids must exist. |
| `sound` | `String` | Optional sound hook. |

The power bar slot is what actually grants the weapon. The shipped bar in
`data/power_bar/classic.tres` has slots whose `weapon_rule` names the rule key;
the card rewires that key to your weapon id. A new deck is a
`data/power_bar/<id>.tres` (`PowerBarDef`), not a new code path.

### Tests that catch mistakes

- `tests/weapons/test_weapon_library.gd::test_every_weapon_kind_has_data_and_vfx`
  checks every kind is represented, PROJECTILE has a pattern, and every named
  VFX id exists.
- `tests/weapons/test_weapon_library.gd::test_rule_strings_name_real_weapons`
  checks the default weapon rules and every upgrade effect ending in
  `_weapon` point at a real weapon.
- `tests/upgrades/test_upgrade_registry.gd::test_loads_all_upgrades_with_valid_rule_keys`
  checks the granting card's effects.
- `tests/weapons/test_power_bar_decks.gd::test_every_bar_validates` checks
  decks, slot ids and slot icon reuse.
- Weapon behaviour tests such as `tests/weapons/test_ripple.gd` are the model
  for a new weapon's mechanics; add one for your weapon.
- `tests/core/test_data_ids_lint.gd::test_no_resource_in_data_fails_to_load`
  catches a malformed `.tres`.
- `tests/skins/test_asset_contract.gd::test_contract_lists_every_key_in_use`
  checks the `card_icon_<card_id>` family is documented.

### Gotchas

- A `PROJECTILE` weapon without `pattern` fails the weapon library test.
- The `essence` must already exist; `tests/weapons/test_fusion.gd::test_every_weapon_names_a_real_essence`
  checks it.
- Do not create a new `_weapon` rule key. Reuse one of the four shipped keys so
  the power bar, upgrades and tests keep working.
- The card may or may not carry the `weapon` tag. Weapon-granting cards that
  should be in the seeded weapon draft use it; alternatives that should not,
  omit it (see `data/upgrades/splat_shotgun.tres`).
- Add the icon alias. Without it the card falls back to placeholder art, and
  existing weapon-card tests assert the alias directly.

---

## 6. A new typing word bank

### Files

- Create `data/typing/words/<id>.tres` (script
  `res://src/typing/word_bank_def.gd`).
- To use it in a level, create or copy a `TypingSegmentDef`
  (`data/typing/segments/<id>.tres`) with `word_bank` pointing at the new bank,
  then list that segment in the stage's `typing_segments`.
- Add a test file that lists the new bank. `tests/typing/test_word_banks.gd`
  enumerates a hard-coded `BANK_PATHS` array; a new bank is not covered until
  a test names it. Do not edit that shipped test.

`data/typing/words/neon_reef.tres` is the example: id `neon_reef`, theme
`"neon reef"`, a large lowercase `words` array, a `phrases` array, and an empty
`ability_words` array.

### `WordBankDef` fields

| Field | Type / default | Notes |
|---|---|---|
| `id` | `StringName` | Unique bank id. |
| `theme` | `String` | Non-empty display theme. |
| `words` | `PackedStringArray` | Plain lowercase a-z tokens, unique. |
| `phrases` | `PackedStringArray` | Normal capitalisation/punctuation is fine; the engine normalises for lower difficulty. |
| `ability_words` | `PackedStringArray` | Commands used by the abilities bank; leave empty for a normal themed bank. |

The rules in `tests/typing/test_word_banks.gd` are the real bar for a themed
bank:

- at least 140 words;
- every word lowercase `a`-`z` and unique;
- at least 18 distinct first letters;
- at least 20 words in each inclusive length band `3-5`, `4-6`, `6-9`, `8-12`;
- at least 30 unique phrases, each 2-8 whitespace-separated words;
- deterministic `pick()`/`pick_phrase()` for the same seed.

`data/typing/words/abilities.tres` is special: `words` must be empty and
`ability_words` must contain exactly the six commands (`purge`, `mend`, `slow`,
`lance`, `echo`, `surge`) in order.

### Tests that catch mistakes

- `tests/typing/test_word_banks.gd::test_all_banks_load` checks ids, themes and
  uniqueness for the banks listed in `BANK_PATHS`.
- `tests/typing/test_word_banks.gd::test_words_are_lowercase_ascii_and_unique`
  checks the word alphabet and duplicates.
- `tests/typing/test_word_banks.gd::test_each_difficulty_band_has_enough_words`
  checks the 140/18/20-per-band bar.
- `tests/typing/test_word_banks.gd::test_phrases_have_two_to_eight_words`
  checks phrase count, length and uniqueness.
- `tests/typing/test_word_banks.gd::test_pick_is_deterministic_for_a_seed`
  checks reproducibility.
- `tests/typing/test_word_banks.gd::test_abilities_bank_has_command_words`
  checks the six-command abilities bank.
- `tests/core/test_data_ids_lint.gd::test_no_resource_in_data_fails_to_load`
  catches a malformed `.tres`.

### Gotchas

- **The existing test does not discover new banks automatically.** It loads the
  exact paths in `BANK_PATHS` and checks the exact `THEMED_IDS` list. A new bank
  needs a test that names it; otherwise content-rule violations (bad casing,
  duplicates, thin length bands) are invisible to CI.
- Do not add a themed bank's words to the abilities bank or vice versa.
- A bank that passes the size bar for the whole array can still fail a band;
  check each band explicitly.
- `TypingSegmentDef.validate()` rejects a segment with no `word_bank` or no
  `roster`; a segment is not a substitute for the bank test.

---

## 7. A new stage wave

### Files

- For a wave in an existing stage, edit that stage's
  `data/stages/<id>.tres` and add a `WaveDef` sub-resource to `waves`.
- For a whole new stage, create `data/stages/<id>.tres` (`StageDef`) and point a
  `LevelDef` at it. The smallest real example is `data/stages/stage_1.tres`
  referenced by `data/levels/level_1.tres`; a new level also needs its art set,
  palette, VFX tint and backgrounds (see `src/levels/level_def.gd`).
- Reuse shipped enemies and bosses. `data/stages/stage_1.tres` is the worked
  example: twenty-two waves, a mid-boss at 23 s, duration 46 s, and the boss at
  the end.

### `WaveDef` fields

| Field | Type / default | Notes |
|---|---|---|
| `time` | `float`, default `0.0` | Seconds after the stage starts. Keep waves in non-decreasing time order. |
| `enemy` | `EnemyDef` | Non-null, with a non-empty id. |
| `count` | `int`, default `5` | Must be at least 1. |
| `interval` | `float`, default `0.25` | Seconds between members (per side for PINCER). |
| `formation` | `0` LINE, `1` COLUMN, `2` V, `3` STAGGER, `4` SNAKE, `5` PINCER | Spawn shape. |
| `y` | `float` in `[0, 1]`, default `0.5` | Spawn height as a fraction of the playfield. |
| `spacing` | `float`, default `48.0` | Member spacing in px. |
| `snake_amplitude` / `snake_period` | `float` | SNAKE path amplitude (px) and period (seconds). |
| `mirrorable` | `bool`, default `true` | The director may flip the wave vertically. |
| `formation_drop` | `bool`, default `false` | Killing every member drops a capsule where the last one died. |

### `StageDef` fields that matter to a wave

`duration` is the wave phase length in seconds; the last wave must arrive
before it. `boss` is required for a playable stage. `mid_boss` is optional;
`mid_boss_time` must be positive and before `duration` when it is set.
`extra_mid_bosses`/`extra_mid_boss_times` are parallel arrays. Also available:
`boss_warning_time` (default 2.5), `scroll_speed`, `layer_speeds`,
`layer_tints`, `ambient` and `typing_segments`. `StageDirector` sorts waves by
time, so raw order is forgiving, but keeping it ordered makes the data lint and
review simpler.

### Tests that catch mistakes

- `tests/stage/test_stage_director.gd::test_stage_data_is_complete` requires at
  least 10 waves, a boss and at least 4 distinct enemy ids for stage 1.
- `tests/stage/test_stage_director.gd::test_spawns_every_wave_then_warns_then_boss`
  checks every wave spawns and the boss warning/boss fire.
- `tests/stage/test_stage_director.gd::test_schedule_is_deterministic_per_seed`
  checks the schedule is stable for a seed.
- `tests/levels/test_stage_data_lint.gd::test_stage5_waves_are_time_ordered`
  checks time order.
- `tests/levels/test_stage_data_lint.gd::test_stage2_waves_name_real_enemies`
  (and the stage 3/4/5 equivalents) checks the enemy is non-null with an id and
  `count >= 1`.
- `tests/levels/test_stage_data_lint.gd::test_stage2_no_parked_shooters_stack`
  (and the stage 3/5 equivalents) rejects two waves of the same parked shooter
  within 3 s on the same lane. A parked shooter is `MoveDef.Kind.SCROLL` or
  `STOP_AND_GO` and has at least one pattern.
- `tests/levels/test_stage_data_lint.gd::test_stage2_boss_times_fit_duration`
  (and the stage 4/5 equivalents) requires the last wave and `mid_boss_time`
  inside `duration`.
- `tests/levels/test_level_2.gd::test_stage_2_waves_name_known_enemies` is the
  per-level model for a new stage.
- `tests/stage/test_formations.gd` contains the formation-shape tests
  (`test_snake_members_trail_the_leader`, `test_v_formation_is_symmetric`,
  `test_pincer_spawns_half_from_left`).

### Gotchas

- The stage lint tests are wired to stages 2-5 with their own constants. A new
  stage needs its own test file; adding a wave to an existing linted stage is
  covered by the existing tests.
- `duration` is not a suggestion: a wave at or after `duration`, or a mid-boss
  at or after it, fails the boss-time check.
- Two parked shooters of the same enemy on one lane inside three seconds is
  rejected. Spread the time or the `y`.
- `count = 0` fails the wave checks; there is no "empty wave" concept.
- The director mirrors `mirrorable` waves and adds rank-based members, so a wave
  that is fair at one y may still produce extra members at higher rank.

---

## Final checklist

- The new file is under the right `data/` folder and uses the right script.
- Its `id` is unique in that folder and snake_case.
- Every referenced id (essence, VFX, weapon, enemy, word bank) exists.
- A new sprite key is documented in `docs/ASSET_CONTRACT.md`; a new card icon
  alias is in `data/art/level1_keys.tres`.
- The focused tests for the content kind pass.
- `timeout 900 tools/run_tests.sh` passes the whole suite, including the seeded
  autopilot guards.
- You did not edit an existing test to make the content fit.
- You did not add a new addon, dependency, network call or hard-coded asset
  path.
