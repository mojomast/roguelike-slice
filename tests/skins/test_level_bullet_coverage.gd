extends GutTest
## TST-10: every bullet sprite key a level's stage can fire must resolve from
## that level's own art folder, not through a search dir or the neon fallback.
## Level 2 keeps its art flat in assets/level2, while levels 3-5 name a
## root_dir; the key set is walked from the shipped data (stage waves ->
## enemies -> patterns -> BulletDef.sprite_key, plus mid-bosses, extra
## mid-bosses and every boss phase/part), never listed by hand.
##
## Level 2 currently ships no bullet PNGs at all, so its four reachable keys
## are the only allow-listed exception (see the const comment). Any new bullet
## key added to a level's stage is still asserted against that level's folder.

const LEVEL_2_PATH := "res://data/levels/level_2.tres"
const LEVEL_3_PATH := "res://data/levels/level_3.tres"
const LEVEL_4_PATH := "res://data/levels/level_4.tres"
const LEVEL_5_PATH := "res://data/levels/level_5.tres"
const LEVEL_2_ROOT := "res://assets/level2"
const LEVEL_3_ROOT := "res://assets/level3"
const LEVEL_4_ROOT := "res://assets/level4"
const LEVEL_5_ROOT := "res://assets/level5"
const ENEMY_DIR := "res://data/enemies"

## assets/level2 has no bullet_*.png yet: the hard-surface pixel set ships
## enemy, boss and pickup art only. Its bespoke bullet keys are still in
## flight, so today they resolve through assets/auditions/hardsurface_pixel
## (or draw the procedural bullet material when no file exists). Listed with
## the reason in docs/progress/TST-10.md; remove a key here once its art lands.
const LEVEL_2_BULLET_KEYS_OUTSIDE_LEVEL_DIR: Array[String] = [
	"bullet_enemy_big",
	"bullet_enemy_needle",
	"bullet_enemy_round",
	"bullet_enemy_violet",
]


func test_level2_bullet_keys_resolve_in_level_dir() -> void:
	_assert_level_bullet_keys_resolve_in_level_dir(
		LEVEL_2_PATH, LEVEL_2_ROOT, LEVEL_2_BULLET_KEYS_OUTSIDE_LEVEL_DIR)


func test_level3_bullet_keys_resolve_in_level_dir() -> void:
	_assert_level_bullet_keys_resolve_in_level_dir(LEVEL_3_PATH, LEVEL_3_ROOT)


func test_level4_bullet_keys_resolve_in_level_dir() -> void:
	_assert_level_bullet_keys_resolve_in_level_dir(LEVEL_4_PATH, LEVEL_4_ROOT)


func test_level5_bullet_keys_resolve_in_level_dir() -> void:
	_assert_level_bullet_keys_resolve_in_level_dir(LEVEL_5_PATH, LEVEL_5_ROOT)


func _assert_level_bullet_keys_resolve_in_level_dir(level_path: String,
		root_dir: String, allowed_keys: Array[String] = []) -> void:
	var level := load(level_path) as LevelDef
	assert_not_null(level, "%s loads" % level_path)
	if level == null:
		return
	var skin := level.art
	assert_not_null(skin, "%s has an art set" % level_path)
	if skin == null:
		return
	var own_root := skin.root_dir
	if own_root == "" and not skin.search_dirs.is_empty():
		own_root = skin.search_dirs[0]
	assert_eq(own_root, root_dir, "%s is rooted at %s" % [level_path, root_dir])

	var keys := _bullet_keys(level)
	assert_gt(keys.size(), 0, "%s fires at least one bullet sprite" % level_path)

	skin.clear_cache()
	var prefix := root_dir + "/"
	var checked := 0
	for key: String in keys:
		if allowed_keys.has(key):
			continue
		var entry: Dictionary = skin.lookup(key)
		var resolved := String(entry.get("path", ""))
		assert_ne(resolved, "", "%s resolves %s through %s"
			% [level_path, key, skin.id])
		assert_true(resolved.begins_with(prefix),
			"%s resolves %s inside %s (got %s)"
			% [level_path, key, root_dir, resolved])
		checked += 1
	if not keys.is_empty() and allowed_keys.is_empty():
		assert_gt(checked, 0, "%s checks at least one level-local bullet" % level_path)


## Every bullet sprite key the level can fire: its stage waves (composed
## through the track when one exists), recursive death-spawn and spawner
## children, the mid-boss, extra mid-bosses, the end boss and every boss
## phase/part pattern.
func _bullet_keys(level: LevelDef) -> Array[String]:
	var keys: Array[String] = []
	var seen_keys := {}
	var seen_defs := {}
	var catalog := ResourceDirectory.index_by_id(ENEMY_DIR)

	var stage: StageDef = level.stage
	if stage == null:
		return keys
	if level.track != null:
		stage = level.track.compose_stage(stage)

	for wave: WaveDef in stage.waves:
		if wave != null and wave.enemy != null:
			_add_enemy_keys(wave.enemy, catalog, keys, seen_keys, seen_defs)
	_add_boss_keys(stage.mid_boss, keys, seen_keys)
	for boss: BossDef in stage.extra_mid_bosses:
		_add_boss_keys(boss, keys, seen_keys)
	_add_boss_keys(stage.boss, keys, seen_keys)
	keys.sort()
	return keys


func _add_enemy_keys(def: EnemyDef, catalog: Dictionary, keys: Array[String],
		seen_keys: Dictionary, seen_defs: Dictionary) -> void:
	if def == null:
		return
	var def_id := int(def.get_instance_id())
	if seen_defs.has(def_id):
		return
	seen_defs[def_id] = true
	for pattern: PatternDef in def.patterns:
		_add_pattern_key(pattern, keys, seen_keys)
	_add_pattern_key(def.death_pattern, keys, seen_keys)
	if def.death_spawn != null and def.death_spawn_count > 0:
		_add_enemy_keys(def.death_spawn, catalog, keys, seen_keys, seen_defs)
	if def.spawn_id != &"":
		var child := catalog.get(def.spawn_id) as EnemyDef
		if child != null:
			_add_enemy_keys(child, catalog, keys, seen_keys, seen_defs)


func _add_boss_keys(def: BossDef, keys: Array[String], seen_keys: Dictionary) -> void:
	if def == null:
		return
	for phase: BossPhaseDef in def.phases:
		if phase == null:
			continue
		for pattern: PatternDef in phase.patterns:
			_add_pattern_key(pattern, keys, seen_keys)
	for part: BossPartDef in def.parts:
		if part == null:
			continue
		for pattern: PatternDef in part.patterns:
			_add_pattern_key(pattern, keys, seen_keys)


func _add_pattern_key(pattern: PatternDef, keys: Array[String],
		seen_keys: Dictionary) -> void:
	if pattern == null or pattern.bullet == null:
		return
	var key := pattern.bullet.sprite_key
	if key == "" or seen_keys.has(key):
		return
	seen_keys[key] = true
	keys.append(key)
