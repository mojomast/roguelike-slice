extends GutTest
## BOON-1 contract tests for the post-boss BoonOffer chooser.


func test_offer_has_distinct_boons() -> void:
	var pool := _mixed_pool()
	for s in 20:
		var chooser := BoonOffer.new(pool, SeededRng.new(s))
		var offer := chooser.make_offer(3)
		assert_eq(offer.size(), 3, "seed %d fills the offer" % s)
		var seen := {}
		for boon in offer:
			var id := BoonOffer.boon_id(boon)
			assert_false(seen.has(id), "seed %d repeats boon %s" % [s, id])
			seen[id] = true
		assert_true(_all_in_pool(offer, pool), "seed %d draws only from the pool" % s)
	var round_trip := BoonOffer.new(_mixed_pool(), SeededRng.new(4))
	var made := round_trip.make_offer(3)
	var saved := round_trip.to_dict()
	var restored := BoonOffer.from_dict(saved)
	assert_eq(restored.current_offer().size(), made.size(), "round trip keeps the offer size")
	assert_true(_same_offer(made, restored.current_offer()), "round trip keeps the offer")
	assert_eq(restored.to_dict()["rng_seed"], round_trip.to_dict()["rng_seed"])


func test_reroll_costs_and_changes_offer() -> void:
	for s in 20:
		var chooser := BoonOffer.new(_mixed_pool(), SeededRng.new(s))
		var before := chooser.make_offer(3)
		assert_eq(chooser.reroll_cost(), BoonOffer.REROLL_COST[0], "first reroll is free")
		var after := chooser.reroll()
		assert_false(_same_offer(before, after), "seed %d reroll changes the set" % s)
	var costs := BoonOffer.new(_mixed_pool(), SeededRng.new(9))
	costs.make_offer(3)
	assert_eq(BoonOffer.REROLL_COST[0], 0, "the first reroll is free")
	var second := costs.reroll()
	assert_eq(costs.total_spent(), BoonOffer.REROLL_COST[0])
	assert_eq(costs.reroll_cost(), BoonOffer.REROLL_COST[1])
	assert_true(BoonOffer.REROLL_COST[1] > BoonOffer.REROLL_COST[0], "reroll costs escalate")
	var third := costs.reroll()
	assert_eq(costs.total_spent(), BoonOffer.REROLL_COST[0] + BoonOffer.REROLL_COST[1])
	assert_false(_same_offer(second, third), "the paid reroll also changes the set")
	var locked := BoonOffer.new(_mixed_pool(), SeededRng.new(12))
	var offer := locked.make_offer(3)
	var picked := locked.pick(1)
	assert_eq(BoonOffer.boon_id(picked), BoonOffer.boon_id(offer[1]), "pick returns the card")
	assert_true(locked.is_locked(), "pick locks the offer")
	var spend_before := locked.total_spent()
	var frozen := locked.reroll()
	assert_eq(locked.total_spent(), spend_before, "a locked reroll charges nothing")
	assert_true(_same_offer(offer, frozen), "a locked reroll keeps the offer")
	assert_true(locked.pick(0).is_empty(), "a locked offer cannot be picked twice")
	assert_eq(locked.skip(), 0, "a picked offer cannot be skipped")
	var skipper := BoonOffer.new(_mixed_pool(), SeededRng.new(13))
	skipper.make_offer(3)
	assert_eq(skipper.reward(), 0)
	assert_eq(skipper.skip(), BoonOffer.SKIP_REWARD, "skip grants the const reward")
	assert_true(skipper.is_locked(), "skip locks the offer")
	assert_eq(skipper.skip(), BoonOffer.SKIP_REWARD, "skip grants once")


func test_rarity_floor_after_boss() -> void:
	var pool := _mixed_pool()
	for s in 20:
		var rare_chooser := BoonOffer.new(pool, SeededRng.new(s))
		var rare_offer := rare_chooser.make_offer(3, "rare")
		assert_true(_has_rarity_at_least(rare_offer, "rare"), "seed %d floors a rare" % s)
		var uncommon_chooser := BoonOffer.new(pool, SeededRng.new(s))
		var uncommon_offer := uncommon_chooser.make_offer(3, "uncommon")
		assert_true(_has_rarity_at_least(uncommon_offer, "uncommon"),
			"seed %d floors an uncommon or better" % s)
	var rerolled := BoonOffer.new(pool, SeededRng.new(6))
	rerolled.make_offer(3, "rare")
	for i in 5:
		var offer := rerolled.reroll()
		assert_true(_has_rarity_at_least(offer, "rare"), "reroll %d keeps the floor" % i)
	var thin_pool: Array[Dictionary] = [
		_boon("thin_a", "common"),
		_boon("thin_b", "common"),
		_boon("thin_c", "common"),
		_boon("thin_rare", "rare"),
	]
	var thin := BoonOffer.new(thin_pool, SeededRng.new(3))
	assert_true(_has_rarity_at_least(thin.make_offer(2, "rare"), "rare"),
		"a single rare in the pool still floors the offer")


func test_small_pool_returns_what_exists() -> void:
	var two: Array[Dictionary] = [_boon("duo_a", "common"), _boon("duo_b", "rare")]
	var pair_offer := BoonOffer.new(two, SeededRng.new(1)).make_offer(3)
	assert_eq(pair_offer.size(), 2, "a two-boon pool deals two cards")
	assert_true(_same_offer(pair_offer, two), "the pair offer is the whole pool")
	var one: Array[Dictionary] = [_boon("solo", "uncommon")]
	var solo_offer := BoonOffer.new(one, SeededRng.new(2)).make_offer(3, "rare")
	assert_eq(solo_offer.size(), 1, "a missing floor rarity still returns what exists")
	assert_eq(BoonOffer.boon_id(solo_offer[0]), "solo")
	var empty_pool: Array[Dictionary] = []
	assert_eq(BoonOffer.new(empty_pool, SeededRng.new(3)).make_offer(3).size(), 0,
		"an empty pool deals nothing")
	var exact: Array[Dictionary] = [
		_boon("exact_a", "common"),
		_boon("exact_b", "uncommon"),
		_boon("exact_c", "rare"),
	]
	var exact_chooser := BoonOffer.new(exact, SeededRng.new(4))
	var first := exact_chooser.make_offer(3)
	var again := exact_chooser.reroll()
	assert_eq(again.size(), 3, "a full pool keeps the offer size")
	assert_true(_same_offer(first, again), "a full pool may repeat its only set")


func _boon(id: String, rarity: String, tags: Array[String] = []) -> Dictionary:
	return {"id": id, "rarity": rarity, "tags": tags}


func _mixed_pool() -> Array[Dictionary]:
	var pool: Array[Dictionary] = []
	pool.append(_boon("common_a", "common", ["weapon"]))
	pool.append(_boon("common_b", "common"))
	pool.append(_boon("common_c", "common"))
	pool.append(_boon("common_d", "common"))
	pool.append(_boon("uncommon_a", "uncommon"))
	pool.append(_boon("uncommon_b", "uncommon", ["weapon"]))
	pool.append(_boon("uncommon_c", "uncommon"))
	pool.append(_boon("rare_a", "rare"))
	pool.append(_boon("rare_b", "rare", ["weapon"]))
	pool.append(_boon("rare_c", "rare"))
	return pool


func _all_in_pool(offer: Array[Dictionary], pool: Array[Dictionary]) -> bool:
	var ids := {}
	for boon in pool:
		ids[BoonOffer.boon_id(boon)] = true
	for boon in offer:
		if not ids.has(BoonOffer.boon_id(boon)):
			return false
	return true


func _has_rarity_at_least(offer: Array[Dictionary], floor_rarity: String) -> bool:
	var floor_rank := BoonOffer.rarity_rank(floor_rarity)
	for boon in offer:
		if BoonOffer.rarity_rank(BoonOffer.boon_rarity(boon)) >= floor_rank:
			return true
	return false


func _same_offer(a: Array[Dictionary], b: Array[Dictionary]) -> bool:
	if a.size() != b.size():
		return false
	var left: Array[String] = []
	var right: Array[String] = []
	for boon in a:
		left.append(BoonOffer.boon_id(boon))
	for boon in b:
		right.append(BoonOffer.boon_id(boon))
	left.sort()
	right.sort()
	for i in left.size():
		if left[i] != right[i]:
			return false
	return true
