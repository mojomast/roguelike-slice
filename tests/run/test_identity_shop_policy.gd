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


func test_transformations_install_on_active_build_and_reject_stale_duplicates_without_payment() -> void:
	var registry := UpgradeRegistry.load_dir()
	var purchased := false
	for seed_value in 64:
		var meta := _shop(seed_value, 2, registry, true)
		for index in meta.stock.size():
			var card := meta.stock[index]
			if card.modifier_id == &"":
				continue
			var wallet := meta.scrap.scrap
			var price := meta.prices[index]
			assert_true(meta.buy(index, null))
			assert_has(meta.run.rack.current().upgrade_ids, card.id)
			assert_false(meta.run.rack.slots[1].upgrade_ids.has(card.id), "purchase does not install on the parked build")
			assert_eq(meta.scrap.scrap, wallet - price)
			var stale := _shop(seed_value, 2, registry, true)
			assert_true(stale.run.rack.current().install(card))
			var stock_before := _ids(stale)
			var wallet_before := stale.scrap.scrap
			assert_false(stale.buy(index, null), "an already-owned build card cannot be charged twice")
			assert_eq(stale.scrap.scrap, wallet_before)
			assert_eq(_ids(stale), stock_before)
			assert_false(stale.scrap.owns(card.id))
			stale.prepare_shop()
			for entry: Dictionary in stale._shop_pool():
				assert_ne(StringName(entry.id), card.id, "owned non-stackable build cards leave the shop pool")
			purchased = true
			break
		if purchased:
			break
	assert_true(purchased, "the fixed seed batch contains a real purchasable transformation")
