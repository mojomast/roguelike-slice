extends GutTest
## Each seed commits to two short guns. Walking capsules stacks that recipe
## instead of collecting the shared catalog.


const SEEDS := 40


func test_two_guns_and_forty_seeds_do_not_collapse() -> void:
	var pairs: Dictionary = {}
	var same := 0
	for seed in SEEDS:
		var live := BuildRecipe.gun_recipe(seed, 0)
		var parked := BuildRecipe.gun_recipe(seed, 1)
		assert_gte(live.size(), 3, "seed %d live recipe is a combo" % seed)
		assert_lte(live.size(), 6, "seed %d live recipe stays short" % seed)
		assert_lt(live.size(), WeaveMods.CAPSULE_LAYERS.size())
		if _sig(live) == _sig(parked):
			same += 1
		pairs[_sig(live) + "|" + _sig(parked)] = true
		var featured := RunVariety.featured_combo(seed)
		for req in featured.requires:
			assert_true(live.has(StringName(String(req))), "seed %d keeps %s" % [seed, req])
	assert_lte(same, 2, "the parked gun matches the live gun on %d seeds" % same)
	assert_gte(pairs.size(), 30, "finished pairs collapsed to %d" % pairs.size())


func test_a_second_lap_stacks_the_recipe() -> void:
	WeaveMods.clear_all()
	var recipe := BuildRecipe.gun_recipe(3, 0)
	WeaveMods.ladder = recipe
	var steps := WeaveMods.CAPSULES_PER_LAYER * recipe.size() * 2
	for _i in steps:
		WeaveMods._on_pickup(&"capsule", Vector2.ZERO)
	var copies := 0
	for id in WeaveMods.from_capsules:
		if id == recipe[0]:
			copies += 1
	assert_eq(copies, 2, "the signature layer stacked")
	var unique: Dictionary = {}
	for id in WeaveMods.from_capsules:
		unique[id] = true
	assert_lt(unique.size(), WeaveMods.CAPSULE_LAYERS.size(), "the lap did not collect the catalog")
	WeaveMods.clear_all()


func test_stamp_dresses_two_different_summaries() -> void:
	var rack := WeaponRack.new()
	BuildRecipe.stamp(rack, 4)
	assert_false(rack.slots[0].recipe.is_empty())
	assert_ne(rack.slots[0].summary, rack.slots[1].summary)
	assert_eq(rack.slots[0].from_capsules.size(), 1)
	assert_gt(rack.slots[1].from_capsules.size(), 1)
	BuildRecipe.stamp(rack, 9)
	assert_eq(rack.slots[0].from_capsules.size(), 1, "a second stamp does not wipe the gun")


func _sig(ids: Array[StringName]) -> String:
	var parts: PackedStringArray = PackedStringArray()
	for id in ids:
		parts.append(String(id))
	return "+".join(parts)
