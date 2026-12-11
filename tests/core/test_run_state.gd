extends GutTest


func test_first_draft_always_offers_a_weapon_card() -> void:
	var registry := UpgradeRegistry.load_dir()
	for s in 25:
		var run := RunState.new(s)
		var offer := run.roll_draft(registry)
		assert_eq(offer.size(), RunState.DRAFT_SIZE)
		var has_weapon := offer.any(func(d: UpgradeDef) -> bool: return "weapon" in d.tags)
		assert_true(has_weapon, "seed %d first draft has a weapon card" % s)


func test_upgrades_feed_rules_and_lives() -> void:
	var run := RunState.new(1)
	var registry := UpgradeRegistry.load_dir()
	run.add_upgrade(registry.get_def(&"extra_ship"))
	run.add_upgrade(registry.get_def(&"rail_driver"))
	assert_eq(run.start_lives(), RunState.START_LIVES + 1)
	assert_eq(run.rules().s("laser_weapon"), "rail")


func test_sector_rng_differs_per_sector() -> void:
	var run := RunState.new(9)
	var a := run.sector_rng().randi_range(0, 1 << 30)
	run.advance()
	var b := run.sector_rng().randi_range(0, 1 << 30)
	assert_ne(a, b)


func test_autoplay_pick_prefers_weapon_cards() -> void:
	var registry := UpgradeRegistry.load_dir()
	var offer: Array[UpgradeDef] = [registry.get_def(&"glass_cannon"), registry.get_def(&"arc_coil"),
		registry.get_def(&"phoenix_core")]
	assert_eq(RunController.autoplay_pick(offer).id, &"arc_coil")
