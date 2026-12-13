extends GutTest
## ENM-V23: four data-only enemy variants for levels 2 and 3. Each reuses its
## base enemy's sprite key (so no new art keys), differs by size and tint, and
## is a harder or faster version of the base. Nothing is wired into a stage yet.

const CONTRACT := "res://docs/ASSET_CONTRACT.md"
const VARIANTS: Array[String] = [
	"res://data/enemies/hornet_elite.tres",
	"res://data/enemies/swarmling_pack.tres",
	"res://data/enemies/plasma_cell_elite.tres",
	"res://data/enemies/vein_crawler_heavy.tres",
]
const BASE_OF := {
	"res://data/enemies/hornet_elite.tres": "res://data/enemies/hornet.tres",
	"res://data/enemies/swarmling_pack.tres": "res://data/enemies/swarmling.tres",
	"res://data/enemies/plasma_cell_elite.tres": "res://data/enemies/plasma_cell.tres",
	"res://data/enemies/vein_crawler_heavy.tres": "res://data/enemies/vein_crawler.tres",
}


func _variant(path: String) -> EnemyDef:
	return load(path) as EnemyDef


func _base(path: String) -> EnemyDef:
	return load(String(BASE_OF[path])) as EnemyDef


func _speed(def: EnemyDef) -> float:
	if def.move == null:
		return 0.0
	return absf(def.move.velocity.x)


func test_variants_load_with_documented_keys() -> void:
	var text := FileAccess.get_file_as_string(CONTRACT)
	assert_ne(text, "", "the asset contract exists")

	var ids := {}
	var names := {}
	for path: String in VARIANTS:
		var def := _variant(path)
		assert_not_null(def, "%s loads" % path)
		if def == null:
			continue
		var base := _base(path)
		assert_not_null(base, "%s names a base" % path)
		if base == null:
			continue

		assert_false(String(def.id).is_empty(), "%s has an id" % path)
		assert_false(ids.has(def.id), "%s id %s is unique" % [path, def.id])
		ids[def.id] = path
		assert_false(def.display_name.is_empty(), "%s names itself" % def.id)
		assert_false(names.has(def.display_name), "%s display name is unique" % def.id)
		names[def.display_name] = true

		assert_eq(def.sprite_key, base.sprite_key, "%s reuses the base sprite key" % def.id)
		assert_true(text.contains("`%s`" % def.sprite_key),
			"the contract documents %s" % def.sprite_key)

	assert_eq(ids.size(), VARIANTS.size(), "every variant has a distinct id")
	assert_eq(names.size(), VARIANTS.size(), "every variant has a distinct name")


func test_variants_are_stronger_or_faster_than_base() -> void:
	for path: String in VARIANTS:
		var def := _variant(path)
		var base := _base(path)
		assert_not_null(def, "%s loads" % path)
		assert_not_null(base, "%s names a base" % path)
		if def == null or base == null:
			continue

		# Every variant is a bigger, tinted take on its base.
		assert_gt(def.size.x, base.size.x, "%s is a wider body" % def.id)
		assert_ne(def.tint, base.tint, "%s is tinted apart from its base" % def.id)

		var e := EnemyFactory.build(def, Vector2(900, 300))
		add_child_autofree(e)
		assert_eq(e.points, def.points, "%s scores its def points" % def.id)
		var health := e.health()
		assert_not_null(health, "%s has health" % def.id)
		if health != null:
			assert_almost_eq(health.max_hp, def.hp, 0.001, "%s builds at its def hp" % def.id)

		match String(def.id):
			"hornet_elite":
				assert_gte(def.hp, base.hp * 1.5, "elite hp is at least +50%")
				assert_gt(def.points, base.points, "elite scores more")
				assert_lt(def.fire_interval, base.fire_interval, "elite fires faster")
			"swarmling_pack":
				assert_lt(def.hp, base.hp, "the pack is more fragile")
				assert_gt(_speed(def), _speed(base), "the pack moves faster")
				assert_gt(def.move.frequency, base.move.frequency, "the pack weaves faster")
			"plasma_cell_elite":
				assert_gte(def.hp, base.hp * 1.5, "elite hp is at least +50%")
				assert_gt(def.points, base.points, "elite scores more")
			"vein_crawler_heavy":
				assert_gte(def.hp, base.hp * 2.0, "the heavy has at least +100% hp")
				assert_gt(def.points, base.points, "the heavy scores more")
				assert_gt(def.fire_interval, base.fire_interval, "the heavy fires slower")
			_:
				fail_test("unexpected variant %s" % def.id)
