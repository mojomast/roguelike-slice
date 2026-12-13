extends GutTest
## ENM-V45: four data-only enemy variants. Each reuses its base enemy's
## documented sprite key and is told apart by tint and size. None of them is
## wired into a stage yet; the stats are the point of this ticket.

const INK: EnemyDef = preload("res://data/enemies/ink_blot.tres")
const INK_ELITE: EnemyDef = preload("res://data/enemies/ink_blot_elite.tres")
const RUBBER: EnemyDef = preload("res://data/enemies/rubber_drone.tres")
const RUBBER_SWARM: EnemyDef = preload("res://data/enemies/rubber_drone_swarm.tres")
const FORGE: EnemyDef = preload("res://data/enemies/forge_drone.tres")
const FORGE_ELITE: EnemyDef = preload("res://data/enemies/forge_drone_elite.tres")
const SLAG: EnemyDef = preload("res://data/enemies/slag_spitter.tres")
const SLAG_HEAVY: EnemyDef = preload("res://data/enemies/slag_spitter_heavy.tres")
const CONTRACT := "res://docs/ASSET_CONTRACT.md"
const ENEMY_DIR := "res://data/enemies"

const VARIANTS: Array[EnemyDef] = [INK_ELITE, RUBBER_SWARM, FORGE_ELITE, SLAG_HEAVY]
const BASES: Array[EnemyDef] = [INK, RUBBER, FORGE, SLAG]


func _documented(text: String, key: String) -> bool:
	return text.contains("`%s`" % key)


func test_variants_load_with_documented_keys() -> void:
	var contract := FileAccess.get_file_as_string(CONTRACT)
	assert_false(contract.is_empty(), "the asset contract exists")

	var ids := {}
	for def: EnemyDef in VARIANTS:
		assert_not_null(def, "a variant loads")
		if def == null:
			continue
		assert_false(def.display_name.is_empty(), "%s names itself" % def.id)
		assert_false(def.sprite_key.is_empty(), "%s names a sprite key" % def.id)
		assert_true(_documented(contract, def.sprite_key),
			"%s uses the documented sprite key %s" % [def.id, def.sprite_key])
		assert_false(ids.has(def.id), "%s has a unique id" % def.id)
		ids[def.id] = true
		assert_not_null(def.move, "%s moves" % def.id)
		assert_gt(def.hp, 0.0, "%s has hp" % def.id)
		assert_gt(def.points, 0, "%s scores" % def.id)

	var catalog_ids := {}
	for enemy: EnemyDef in ResourceDirectory.load_all(ENEMY_DIR):
		assert_false(catalog_ids.has(enemy.id),
			"the enemy catalog keeps id %s unique" % enemy.id)
		catalog_ids[enemy.id] = true
	for def: EnemyDef in VARIANTS:
		if def != null:
			assert_true(catalog_ids.has(def.id),
				"%s is catalogued exactly once" % def.id)


func test_variants_are_stronger_or_faster_than_base() -> void:
	assert_eq(INK_ELITE.sprite_key, INK.sprite_key, "the ink elite reuses its base art")
	assert_eq(RUBBER_SWARM.sprite_key, RUBBER.sprite_key, "the rubber swarm reuses its base art")
	assert_eq(FORGE_ELITE.sprite_key, FORGE.sprite_key, "the forge elite reuses its base art")
	assert_eq(SLAG_HEAVY.sprite_key, SLAG.sprite_key, "the slag heavy reuses its base art")

	for i in VARIANTS.size():
		var variant := VARIANTS[i]
		var base := BASES[i]
		assert_ne(variant.size, base.size, "%s changes size" % variant.id)
		assert_ne(variant.tint, base.tint, "%s changes tint" % variant.id)

	assert_gte(INK_ELITE.hp, INK.hp * 1.5, "the ink elite gains 50-100% hp")
	assert_lte(INK_ELITE.hp, INK.hp * 2.0, "the ink elite stays under double hp")
	assert_lte(INK_ELITE.fire_interval, INK.fire_interval / 1.25 + 0.001,
		"the ink elite fires about 25% faster")
	assert_gt(INK_ELITE.points, INK.points, "the ink elite scores more")

	assert_lt(RUBBER_SWARM.hp, RUBBER.hp, "the rubber swarm is frailer")
	assert_gt(RUBBER_SWARM.move.velocity.length(), RUBBER.move.velocity.length(),
		"the rubber swarm flies faster")
	assert_gt(RUBBER_SWARM.points, RUBBER.points, "the rubber swarm scores more")

	assert_gte(FORGE_ELITE.hp, FORGE.hp * 1.5, "the forge elite gains 50-100% hp")
	assert_lte(FORGE_ELITE.hp, FORGE.hp * 2.0, "the forge elite stays under double hp")
	assert_false(FORGE_ELITE.patterns.is_empty(), "the forge elite gains a volley")
	assert_lt(FORGE_ELITE.fire_interval, 2.5, "the forge elite fires at a sane pace")
	assert_gt(FORGE_ELITE.points, FORGE.points, "the forge elite scores more")

	assert_gte(SLAG_HEAVY.hp, SLAG.hp * 2.0, "the slag heavy doubles its hp")
	assert_gt(SLAG_HEAVY.fire_interval, SLAG.fire_interval, "the slag heavy fires slower")
	assert_gt(SLAG_HEAVY.points, SLAG.points, "the slag heavy scores more")
	assert_lt(SLAG_HEAVY.move.velocity.length(), SLAG.move.velocity.length(),
		"the slag heavy moves slower")
