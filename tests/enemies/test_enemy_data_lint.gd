extends GutTest
## TST-13: lint every data/enemies/*.tres. Guards the enemy data contract so a
## typo or a missing reference fails CI before it fails on camera. Test-only:
## no production code, data or art is changed here.

const ENEMY_DIR := "res://data/enemies"
const CONTRACT_PATH := "res://docs/ASSET_CONTRACT.md"


func _enemy_defs() -> Array[Resource]:
	var defs := ResourceDirectory.load_all(ENEMY_DIR)
	assert_gt(defs.size(), 0, "the enemy folder ships at least one .tres")
	return defs


func _loads(res: Resource) -> bool:
	if res == null:
		return false
	if res.resource_path.is_empty():
		return true
	return ResourceLoader.load(res.resource_path) != null


func test_every_enemy_has_positive_hp_size_and_hitbox() -> void:
	for res: Resource in _enemy_defs():
		var def := res as EnemyDef
		assert_not_null(def, "%s is an EnemyDef" % res.resource_path)
		if def == null:
			continue
		assert_gt(def.hp, 0.0, "%s has positive hp" % def.id)
		assert_gt(def.size.x, 0.0, "%s has positive size.x" % def.id)
		assert_gt(def.size.y, 0.0, "%s has positive size.y" % def.id)
		assert_gt(def.hitbox_radius, 0.0, "%s has a positive hitbox radius" % def.id)
		assert_gte(def.points, 0, "%s scores no negative points" % def.id)


func test_enemy_patterns_and_move_exist() -> void:
	for res: Resource in _enemy_defs():
		var def := res as EnemyDef
		if def == null:
			continue
		assert_not_null(def.move, "%s sets a move" % def.id)
		if def.patterns.is_empty():
			continue
		assert_gt(def.fire_interval, 0.0, "%s fires on a positive interval" % def.id)
		for pattern: PatternDef in def.patterns:
			assert_not_null(pattern, "%s has no null pattern" % def.id)
			assert_true(_loads(pattern), "%s pattern loads" % def.id)


func test_enemy_death_spawn_references_exist() -> void:
	for res: Resource in _enemy_defs():
		var def := res as EnemyDef
		if def == null:
			continue
		assert_gte(def.death_spawn_count, 0, "%s death spawn count is not negative" % def.id)
		if def.death_pattern != null:
			assert_true(_loads(def.death_pattern), "%s death pattern loads" % def.id)
		if def.death_spawn != null:
			assert_true(_loads(def.death_spawn), "%s death spawn loads" % def.id)
			assert_ne(def.death_spawn.id, def.id, "%s does not spawn itself" % def.id)


func test_enemy_sprite_keys_are_nonempty_and_documented() -> void:
	var contract := FileAccess.get_file_as_string(CONTRACT_PATH)
	assert_false(contract.is_empty(), "the asset contract is readable")
	for res: Resource in _enemy_defs():
		var def := res as EnemyDef
		if def == null:
			continue
		var key := def.sprite_key.strip_edges()
		assert_false(key.is_empty(), "%s names a sprite key" % def.id)
		if key.is_empty():
			continue
		assert_true(contract.contains(key), "%s sprite key %s is in the asset contract" % [def.id, key])
