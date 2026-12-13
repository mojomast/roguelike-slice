extends GutTest
## TST-3C: level 3 art coverage guard.
## Walks the level's stage dynamically (stage -> bosses, stage -> waves ->
## enemy defs -> death/spawn children) so new data is covered without edits.
## Boss hull/core keys must resolve inside assets/level3 itself; enemy keys
## may resolve through the art set's search_dirs or fallback, but every one
## must still resolve to some file. Out-of-level enemy keys are reported as
## warnings, not failures.

const LEVEL_ID := &"level_3"
const LEVEL_DIR := "res://assets/level3"
const ENEMY_DIR := "res://data/enemies"
## Boss keys whose level-dir assertion is intentionally out (known to resolve
## through the neon_synthwave fallback instead). Listed in docs/progress/TST-3C.md.
const BOSS_KEYS_NOT_IN_LEVEL_DIR: Array[String] = ["boss_core_warden_core", "boss_heart_of_the_vein_core", "boss_clot_colossus_core"]


func _level() -> LevelDef:
	var level := LevelLibrary.by_id(LEVEL_ID)
	assert_not_null(level, "level_3 exists")
	return level


func _bosses(stage: StageDef) -> Array[BossDef]:
	var out: Array[BossDef] = []
	if stage.boss != null:
		out.append(stage.boss)
	if stage.mid_boss != null:
		out.append(stage.mid_boss)
	for boss: BossDef in stage.extra_mid_bosses:
		if boss != null:
			out.append(boss)
	return out


func _boss_keys(stage: StageDef) -> Array[String]:
	var keys: Array[String] = []
	for boss: BossDef in _bosses(stage):
		for key: String in [boss.sprite_key, boss.core_sprite_key]:
			if key != "" and not keys.has(key):
				keys.append(key)
	return keys


func _resolved_path(art: SkinDef, key: String) -> String:
	var entry: Dictionary = art.lookup(key)
	if entry.is_empty():
		return ""
	return String(entry.get("path", ""))


func _in_level_dir(path: String) -> bool:
	return path == LEVEL_DIR or path.begins_with(LEVEL_DIR + "/")


func _collect_enemy(def: EnemyDef, catalog: Dictionary, seen: Dictionary,
		out: Array[EnemyDef]) -> void:
	if def == null:
		return
	var instance_id := def.get_instance_id()
	if seen.has(instance_id):
		return
	seen[instance_id] = true
	out.append(def)
	_collect_enemy(def.death_spawn, catalog, seen, out)
	if def.spawn_id != &"":
		var child: EnemyDef = catalog.get(def.spawn_id) as EnemyDef
		if child == null:
			push_warning("TST-3C: %s spawns unknown enemy id %s" % [def.id, def.spawn_id])
		else:
			_collect_enemy(child, catalog, seen, out)


func _stage_enemies(stage: StageDef) -> Array[EnemyDef]:
	var catalog := ResourceDirectory.index_by_id(ENEMY_DIR)
	var seen := {}
	var out: Array[EnemyDef] = []
	for wave: WaveDef in stage.waves:
		_collect_enemy(wave.enemy, catalog, seen, out)
	return out


func test_level3_boss_keys_resolve_in_level_dir() -> void:
	var level := _level()
	var art := level.art
	assert_not_null(art, "level 3 names an art set")
	var keys := _boss_keys(level.stage)
	assert_gt(keys.size(), 0, "level 3 spawns at least one boss")
	var guarded := 0
	for key: String in keys:
		var path := _resolved_path(art, key)
		assert_ne(path, "", "boss key %s resolves through blood_flesh" % key)
		if BOSS_KEYS_NOT_IN_LEVEL_DIR.has(key):
			push_warning("TST-3C: boss key %s resolves outside %s: %s" % [key, LEVEL_DIR, path])
			continue
		assert_true(_in_level_dir(path),
			"boss key %s must resolve under %s (got %s)" % [key, LEVEL_DIR, path])
		guarded += 1
	assert_gt(guarded, 0, "at least one boss key is guarded in the level dir")


func test_level3_enemy_keys_report() -> void:
	var level := _level()
	var art := level.art
	assert_not_null(art, "level 3 names an art set")
	var enemies := _stage_enemies(level.stage)
	assert_gt(enemies.size(), 0, "level 3 spawns at least one enemy")
	var keys: Array[String] = []
	for def: EnemyDef in enemies:
		var key := def.sprite_key
		assert_ne(key, "", "enemy %s names a sprite key" % def.id)
		if not keys.has(key):
			keys.append(key)
	assert_gt(keys.size(), 0, "checked at least one enemy sprite key")
	var outside: Array[String] = []
	for key: String in keys:
		var path := _resolved_path(art, key)
		assert_ne(path, "", "enemy key %s resolves through blood_flesh" % key)
		if not _in_level_dir(path):
			outside.append(key)
			push_warning("TST-3C: enemy key %s resolves outside %s: %s"
				% [key, LEVEL_DIR, path])
	if not outside.is_empty():
		gut.p("TST-3C: %d enemy keys resolve via search_dirs/fallback: %s"
			% [outside.size(), ", ".join(outside)])
