extends GutTest


func _ids(offer: Array[UpgradeDef]) -> Array[StringName]:
	var out: Array[StringName] = []
	for card in offer:
		out.append(card.id)
	return out


func test_classic_drafts_match_the_pre_identity_pool_across_sectors_and_rarity() -> void:
	var full := UpgradeRegistry.load_dir()
	var classic := UpgradeRegistry.new()
	for card in full.all():
		if card.archetype_id == &"":
			classic.add(card)
	for seed in 12:
		for boosted in [false, true]:
			var actual := RunState.new(seed)
			var expected := RunState.new(seed)
			if boosted:
				actual.active_route = RunState.RouteNode.new()
				expected.active_route = RunState.RouteNode.new()
				actual.active_route.rarity_bonus = 0.5
				expected.active_route.rarity_bonus = 0.5
			for sector in RunState.TOTAL_SECTORS:
				actual.sector = sector
				expected.sector = sector
				var offer := actual.roll_draft(full)
				var reference := expected.roll_draft(classic)
				assert_eq(_ids(offer), _ids(reference), "seed %d sector %d" % [seed, sector])
				actual.add_upgrade(offer[0])
				expected.add_upgrade(reference[0])


func test_live_campaign_still_offers_both_admitted_identities() -> void:
	var registry := UpgradeRegistry.load_dir()
	var run := RunState.new(7)
	run.variety_seed = 7
	assert_has(_ids(run.roll_draft(registry)), &"archetype_mirror_engine")
	run.sector = 1
	assert_has(_ids(run.roll_draft(registry)), &"archetype_solar_lance")
