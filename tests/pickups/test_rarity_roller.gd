extends GutTest
## RARITY-1: standalone loot rarity selection with luck, depth and pity.


func test_weights_respect_luck() -> void:
	var roller := RarityRoller.new()
	var plain: Dictionary = roller.weights_for(0.0, 0)
	var lucky: Dictionary = roller.weights_for(RarityRoller.LUCK_MAX, 0)
	for tier: int in RarityRoller.HIGH_TIERS:
		assert_gt(float(lucky[tier]), float(plain[tier]),
			"luck raises %s" % RarityRoller.tier_name(tier))
	assert_lt(float(lucky[RarityRoller.Tier.COMMON]), float(plain[RarityRoller.Tier.COMMON]),
		"luck drains COMMON")

	var shallow: Dictionary = roller.weights_for(0.0, 0)
	var deep: Dictionary = roller.weights_for(0.0, 40)
	for tier: int in RarityRoller.FLOOR_TIERS:
		assert_gt(float(deep[tier]), float(shallow[tier]),
			"depth raises the %s floor" % RarityRoller.tier_name(tier))
	assert_lt(float(deep[RarityRoller.Tier.COMMON]), float(shallow[RarityRoller.Tier.COMMON]),
		"a deeper floor takes share from COMMON")


func test_pity_counter_guarantees_rare() -> void:
	var roller := RarityRoller.new()
	roller.pity_after = 1
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242
	var streak := 0
	for i in 300:
		var tier: int = roller.roll(rng, 0.0, 0)
		if tier < RarityRoller.Tier.RARE:
			streak += 1
			assert_lte(streak, roller.pity_after,
				"pity forces RARE+ after %d low rolls" % roller.pity_after)
		else:
			streak = 0
	assert_eq(roller.pity_streak, streak, "the counter tracks the live streak")

	var lucky_roller := RarityRoller.new()
	lucky_roller.pity_after = 0
	var lucky_rng := RandomNumberGenerator.new()
	lucky_rng.seed = 99
	var saw_rare := false
	for i in 500:
		var tier: int = lucky_roller.roll(lucky_rng, 0.0, 0)
		if tier >= RarityRoller.Tier.RARE:
			saw_rare = true
			assert_eq(lucky_roller.pity_streak, 0, "a RARE+ roll resets the pity counter")
			break
	assert_true(saw_rare, "a RARE+ roll occurs within 500 rolls")

	lucky_roller.pity_streak = 3
	var snapshot: Dictionary = lucky_roller.to_dict()
	var restored := RarityRoller.new()
	restored.from_dict(snapshot)
	assert_eq(restored.pity_after, lucky_roller.pity_after, "pity_after round-trips")
	assert_eq(restored.pity_streak, 3, "pity_streak round-trips")


func test_roll_is_deterministic_for_seed() -> void:
	var a := RarityRoller.new()
	var b := RarityRoller.new()
	var rng_a := RandomNumberGenerator.new()
	var rng_b := RandomNumberGenerator.new()
	rng_a.seed = 1234567
	rng_b.seed = 1234567
	var seq_a: Array[int] = []
	var seq_b: Array[int] = []
	for i in 100:
		seq_a.append(a.roll(rng_a, 0.5, 4))
		seq_b.append(b.roll(rng_b, 0.5, 4))
	assert_eq(seq_a, seq_b, "same seed, luck and depth replay the same tiers")
	assert_eq(a.pity_streak, b.pity_streak, "pity state matches too")


func test_weights_sum_to_one() -> void:
	var roller := RarityRoller.new()
	for luck: float in [0.0, 0.75, RarityRoller.LUCK_MAX]:
		for depth: int in [0, 5, 25]:
			var weights: Dictionary = roller.weights_for(luck, depth)
			var total := 0.0
			for tier: int in RarityRoller.ALL_TIERS:
				var weight: float = float(weights[tier])
				assert_gt(weight, 0.0,
					"%s stays possible at luck %.2f depth %d" % [
						RarityRoller.tier_name(tier), luck, depth,
					])
				total += weight
			assert_almost_eq(total, 1.0, 0.0001,
				"weights sum to one at luck %.2f depth %d" % [luck, depth])
