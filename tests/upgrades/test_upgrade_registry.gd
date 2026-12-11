extends GutTest


func test_loads_all_upgrades_with_valid_rule_keys() -> void:
	var reg := UpgradeRegistry.load_dir()
	assert_gte(reg.size(), 18)
	for u in reg.all():
		assert_ne(u.description, "", "%s has a description" % u.id)
		for key in u.effects:
			assert_true(RuleSet.DEFAULTS.has(key), "%s uses known rule %s" % [u.id, key])


func test_offer_is_unique_and_skips_owned_non_stackables() -> void:
	var reg := UpgradeRegistry.load_dir()
	var rng := SeededRng.new(3)
	for i in 30:
		var offer := reg.roll_offer(rng, [&"rail_driver"], 3)
		var ids := {}
		for u in offer:
			assert_false(ids.has(u.id), "no duplicates")
			ids[u.id] = true
			assert_ne(u.id, &"rail_driver", "owned non-stackable never offered")


func test_require_tag_guarantees_one_card() -> void:
	var reg := UpgradeRegistry.load_dir()
	var offer := reg.roll_offer(SeededRng.new(8), [], 3, "weapon")
	assert_true(offer.any(func(u: UpgradeDef) -> bool: return "weapon" in u.tags))
