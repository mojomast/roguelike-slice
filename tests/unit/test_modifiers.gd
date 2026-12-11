extends GutTest


func _def(id: StringName, effects: Dictionary, stackable := false, rarity := ModifierDef.Rarity.COMMON) -> ModifierDef:
	var d := ModifierDef.new()
	d.id = id
	d.effects = effects
	d.stackable = stackable
	d.rarity = rarity
	return d


func test_defaults_are_classic_snake() -> void:
	var r := RuleSet.new()
	assert_false(r.b("wrap_edges"))
	assert_false(r.b("self_bite_cuts"))
	assert_eq(r.i("food_count"), 1)
	assert_eq(r.i("grow_per_food"), 1)
	assert_eq(r.f("speed_scale"), 1.0)


func test_numbers_add_and_bools_or() -> void:
	var r := RuleSet.from_modifiers([
		_def(&"a", {"food_count": 1, "wrap_edges": true}),
		_def(&"b", {"food_count": 2, "wrap_edges": false}),
	])
	assert_eq(r.i("food_count"), 4)
	assert_true(r.b("wrap_edges"))


func test_speed_scale_multiplies() -> void:
	var r := RuleSet.from_modifiers([_def(&"a", {"speed_scale": 1.5}), _def(&"b", {"speed_scale": 2.0})])
	assert_almost_eq(r.f("speed_scale"), 3.0, 0.0001)


func test_unknown_key_is_rejected() -> void:
	var r := RuleSet.from_modifiers([_def(&"bad", {"not_a_rule": 5})])
	assert_false(r.values.has("not_a_rule"))
	assert_push_error("unknown rule key")


func test_registry_loads_all_shipped_modifiers() -> void:
	var reg := ModifierRegistry.load_dir()
	assert_gte(reg.size(), 12)
	for def in reg.all():
		assert_ne(String(def.id), "", "every modifier has an id")
		assert_ne(def.display_name, "", "%s has a name" % def.id)
		assert_ne(def.description, "", "%s has a description" % def.id)
		for key in def.effects:
			assert_true(RuleSet.DEFAULTS.has(key), "%s uses known key %s" % [def.id, key])


func test_every_shipped_modifier_changes_at_least_one_rule() -> void:
	var base := RuleSet.new()
	for def in ModifierRegistry.load_dir().all():
		var r := RuleSet.from_modifiers([def])
		assert_ne(r.values, base.values, "%s must bend a rule" % def.id)


func test_offer_is_distinct_and_seeded() -> void:
	var reg := ModifierRegistry.load_dir()
	var a := reg.roll_offer(SeededRng.new(5), [], 3)
	var b := reg.roll_offer(SeededRng.new(5), [], 3)
	assert_eq(a.size(), 3)
	assert_eq(a, b)
	assert_ne(a[0].id, a[1].id)
	assert_ne(a[1].id, a[2].id)
	assert_ne(a[0].id, a[2].id)


func test_offer_skips_owned_non_stackable() -> void:
	var reg := ModifierRegistry.new()
	reg.add(_def(&"once", {"wrap_edges": true}, false))
	reg.add(_def(&"many", {"food_count": 1}, true))
	var offer := reg.roll_offer(SeededRng.new(1), [&"once", &"many"], 3)
	assert_eq(offer.size(), 1)
	assert_eq(offer[0].id, &"many")


func test_duplicate_ids_rejected() -> void:
	var reg := ModifierRegistry.new()
	reg.add(_def(&"x", {}))
	reg.add(_def(&"x", {}))
	assert_eq(reg.size(), 1)
	assert_push_error("Duplicate modifier id")
