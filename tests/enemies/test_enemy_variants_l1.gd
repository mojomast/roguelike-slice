extends GutTest
## ENM-V1: four data-only level 1 enemy variants. Each reuses its base
## enemy's documented sprite key, so art needs no new keys; tint, size,
## stats and pattern selection set them apart. None is wired into a stage.

const CONTRACT := "res://docs/ASSET_CONTRACT.md"

const DART: EnemyDef = preload("res://data/enemies/dart.tres")
const LANCER: EnemyDef = preload("res://data/enemies/lancer.tres")
const BOMBER: EnemyDef = preload("res://data/enemies/bomber.tres")
const SNIPER: EnemyDef = preload("res://data/enemies/sniper.tres")

const DART_SWARM: EnemyDef = preload("res://data/enemies/dart_swarm.tres")
const LANCER_ELITE: EnemyDef = preload("res://data/enemies/lancer_elite.tres")
const BOMBER_HEAVY: EnemyDef = preload("res://data/enemies/bomber_heavy.tres")
const SNIPER_ELITE: EnemyDef = preload("res://data/enemies/sniper_elite.tres")


func _bases() -> Array[EnemyDef]:
	return [DART, LANCER, BOMBER, SNIPER]


func _variants() -> Array[EnemyDef]:
	return [DART_SWARM, LANCER_ELITE, BOMBER_HEAVY, SNIPER_ELITE]


func test_variants_load_with_documented_keys() -> void:
	var text := FileAccess.get_file_as_string(CONTRACT)
	assert_ne(text, "", "the asset contract exists")

	var base_ids: Array[StringName] = []
	for base in _bases():
		base_ids.append(base.id)

	var seen: Array[StringName] = []
	for variant in _variants():
		assert_not_null(variant, "the variant resource loads")
		assert_false(variant.id.is_empty(), "the variant has an id")
		assert_false(seen.has(variant.id), "id %s is unique among the variants" % variant.id)
		assert_false(base_ids.has(variant.id), "id %s does not shadow a base enemy" % variant.id)
		seen.append(variant.id)

		assert_false(variant.display_name.is_empty(), "the variant has a display name")
		assert_not_null(variant.move, "the variant has a move recipe")
		assert_false(variant.sprite_key.is_empty(), "the variant names a sprite key")
		assert_true(text.contains("`%s`" % variant.sprite_key),
				"the contract documents %s" % variant.sprite_key)


func test_variants_are_stronger_or_faster_than_base() -> void:
	assert_eq(DART_SWARM.sprite_key, DART.sprite_key, "the swarm reuses the dart art")
	assert_lt(DART_SWARM.hp, DART.hp, "the swarm is frailer than a dart")
	assert_gt(DART_SWARM.points, DART.points, "the swarm is worth more")
	assert_gt(absf(DART_SWARM.move.velocity.x), absf(DART.move.velocity.x),
			"the swarm flies faster")
	assert_gt(DART_SWARM.move.frequency, DART.move.frequency, "the swarm weaves faster")

	assert_eq(LANCER_ELITE.sprite_key, LANCER.sprite_key, "the elite reuses the lancer art")
	assert_gt(LANCER_ELITE.hp, LANCER.hp * 1.5, "the elite is much tougher")
	assert_gt(LANCER_ELITE.points, LANCER.points, "the elite is worth more")
	assert_false(LANCER_ELITE.patterns.is_empty(), "the elite adds a firing pattern")
	assert_lt(LANCER_ELITE.fire_interval, LANCER.fire_interval, "the elite fires faster")

	assert_eq(BOMBER_HEAVY.sprite_key, BOMBER.sprite_key, "the heavy reuses the bomber art")
	assert_gte(BOMBER_HEAVY.hp, BOMBER.hp * 2.0, "the heavy doubles the bomber's hp")
	assert_gt(BOMBER_HEAVY.points, BOMBER.points, "the heavy is worth more")
	assert_lt(absf(BOMBER_HEAVY.move.velocity.x), absf(BOMBER.move.velocity.x),
			"the heavy is slower")
	assert_gt(BOMBER_HEAVY.fire_interval, BOMBER.fire_interval, "the heavy drops slower")

	assert_eq(SNIPER_ELITE.sprite_key, SNIPER.sprite_key, "the elite reuses the sniper art")
	assert_gt(SNIPER_ELITE.hp, SNIPER.hp, "the elite is tougher")
	assert_gt(SNIPER_ELITE.points, SNIPER.points, "the elite is worth more")
	assert_lt(SNIPER_ELITE.fire_interval, SNIPER.fire_interval, "the elite fires faster")
	assert_lt(SNIPER_ELITE.telegraph, SNIPER.telegraph, "the elite telegraphs faster")
