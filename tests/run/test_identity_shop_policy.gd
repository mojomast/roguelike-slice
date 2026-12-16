extends GutTest


func _shop(seed_value: int, sector: int, registry: UpgradeRegistry,
		live_campaign: bool = false) -> RunMeta:
	var run := RunState.new(seed_value)
	run.sector = sector
	if live_campaign:
		run.variety_seed = seed_value
	var meta := RunMeta.new()
	meta.begin(run, null, registry)
	meta.scrap.earn(1000, "test")
	meta.prepare_shop()
	return meta


func _ids(meta: RunMeta) -> Array[StringName]:
	var ids: Array[StringName] = []
	for card in meta.stock:
		ids.append(card.id)
	return ids


func test_classic_shop_stock_prices_and_rerolls_match_pre_transformation_catalog() -> void:
	var current := UpgradeRegistry.load_dir()
	var legacy := UpgradeRegistry.new()
	for card in current.all():
		if card.modifier_id == &"":
			legacy.add(card)
	for seed_value in 16:
		for sector in range(1, 5):
			var expected := _shop(seed_value, sector, legacy)
			var actual := _shop(seed_value, sector, current)
			assert_eq(_ids(actual), _ids(expected), "classic stock %s/%s" % [seed_value, sector])
			assert_eq(actual.prices, expected.prices)
			assert_eq(actual.reroll_prompt(), expected.reroll_prompt())
			assert_eq(_ids(actual), _ids(expected), "classic reroll %s/%s" % [seed_value, sector])
			assert_eq(actual.prices, expected.prices)
			assert_eq(actual.scrap.scrap, expected.scrap.scrap)


func test_live_campaign_shops_offer_all_six_transformations_across_fixed_seeds() -> void:
	var registry := UpgradeRegistry.load_dir()
	var seen: Dictionary = {}
	for seed_value in 64:
		for sector in range(1, 5):
			var meta := _shop(seed_value, sector, registry, true)
			for card in meta.stock:
				if card.modifier_id != &"":
					seen[card.modifier_id] = true
	var count := 0
	for card in registry.all():
		if card.modifier_id != &"":
			count += 1
			assert_has(seen, card.modifier_id)
	assert_eq(count, 6)
