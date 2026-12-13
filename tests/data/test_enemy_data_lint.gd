extends GutTest
## TST-30: read-only lint over the shipped enemy data. Loads every
## data/enemies/*.tres, checks it is an EnemyDef with sane stats and an id that
## matches its file name, resolves its sprite key through the shipped art sets,
## and verifies every enemy id a data/stages/*.tres wave references has a
## data/enemies file. Test-only: no production code, data or art is changed.
##
## Known issues are exempt until their owning content ticket raises the value.
## docs/progress/TST-30.md lists each offender and why it is exempt.
const ENEMY_DIR := "res://data/enemies"
const STAGE_DIR := "res://data/stages"
const ART_DIR := "res://data/art"
const MIN_HP := 1.0
const KNOWN_ISSUES: Array[String] = [
	"dart_swarm",
	"parasite",
	"plasma_cell",
	"rubber_drone_swarm",
	"swarmling_pack",
]


func _enemy_defs() -> Array[Resource]:
	var defs := ResourceDirectory.load_all(ENEMY_DIR)
	assert_gt(defs.size(), 0, "the enemy folder ships at least one .tres")
	return defs


func _art_sets() -> Array[SkinDef]:
	var skins: Array[SkinDef] = []
	for res: Resource in ResourceDirectory.load_all(ART_DIR):
		if res is SkinDef:
			skins.append(res as SkinDef)
	return skins


func _known(id: String) -> bool:
	return KNOWN_ISSUES.has(id)


func _resolve_key(skins: Array[SkinDef], key: String) -> String:
	for skin: SkinDef in skins:
		var entry := skin.lookup(key)
		if not entry.is_empty():
			return String(entry.get("path", ""))
	return ""


func test_every_enemy_def_loads_with_sane_stats() -> void:
	var defs := _enemy_defs()
	for res: Resource in defs:
		var def := res as EnemyDef
		assert_not_null(def, "%s is an EnemyDef" % res.resource_path)
		if def == null:
			continue
		var id := String(def.id)
		var base := res.resource_path.get_file().get_basename()
		assert_false(id.is_empty(), "%s has a non-empty id" % res.resource_path)
		assert_eq(id, base, "%s id matches its file name" % res.resource_path)
		if _known(id):
			continue
		assert_gte(def.hp, MIN_HP, "%s hp is at least %.1f (got %.2f)" % [id, MIN_HP, def.hp])
		var speed := 0.0
		if def.move != null:
			speed = def.move.velocity.length()
		assert_gte(speed, 0.0, "%s speed is not negative (got %.2f)" % [id, speed])
		assert_gte(def.points, 0, "%s score is not negative (got %d)" % [id, def.points])


func test_every_enemy_sprite_key_resolves() -> void:
	var skins := _art_sets()
	assert_gt(skins.size(), 0, "the art folder ships at least one art set")
	for res: Resource in _enemy_defs():
		var def := res as EnemyDef
		if def == null:
			continue
		var id := String(def.id)
		var key := def.sprite_key.strip_edges()
		assert_false(key.is_empty(), "%s names a sprite key" % id)
		if key.is_empty():
			continue
		assert_false(_resolve_key(skins, key).is_empty(),
			"%s sprite key %s resolves through a shipped art set" % [id, key])


func test_every_enemy_in_a_stage_exists() -> void:
	var catalog := ResourceDirectory.index_by_id(ENEMY_DIR)
	var stages := ResourceDirectory.load_all(STAGE_DIR)
	assert_gt(stages.size(), 0, "the stage folder ships at least one .tres")
	var checked := 0
	for res: Resource in stages:
		var stage := res as StageDef
		assert_not_null(stage, "%s is a StageDef" % res.resource_path)
		if stage == null:
			continue
		for i in stage.waves.size():
			var wave: WaveDef = stage.waves[i]
			var label := "%s wave %d" % [stage.id, i]
			assert_not_null(wave, "%s is authored" % label)
			if wave == null or wave.enemy == null:
				continue
			var id := String(wave.enemy.id)
			assert_false(id.is_empty(), "%s names an enemy id" % label)
			assert_true(catalog.has(StringName(id)),
				"%s enemy id %s exists in data/enemies" % [label, id])
			assert_true(ResourceLoader.exists(ENEMY_DIR.path_join(id + ".tres")),
				"%s enemy id %s has a data file" % [label, id])
			checked += 1
	assert_gt(checked, 0, "the shipped stages spawn at least one enemy")
