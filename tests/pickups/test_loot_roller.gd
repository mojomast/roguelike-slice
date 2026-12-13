extends GutTest
## DROP-1: weighted loot rolls with a pity guarantee.

const ROLLS := 4000
## Absolute proportion tolerance: 3 percentage points (about 0.03), which is
## several standard errors at ROLLS samples.
const TOLERANCE := 0.03


func test_weights_respected_over_many_rolls() -> void:
	var rng := _seeded(7)
	var roller := LootRoller.new(_weighted_entries(), rng)
	roller.pity_rarities.clear()
	var capsules := 0
	var bombs := 0
	var medals := 0
	for i in ROLLS:
		match roller.roll():
			"capsule":
				capsules += 1
			"bomb":
				bombs += 1
			"medal":
				medals += 1
			var other:
				fail_test("roll %d returned an id outside the table: %s" % [i, other])
	assert_almost_eq(float(capsules) / ROLLS, 0.6, TOLERANCE,
		"weight 6 of 10 rolls about 60%% (tolerance %.2f)" % TOLERANCE)
	assert_almost_eq(float(bombs) / ROLLS, 0.3, TOLERANCE,
		"weight 3 of 10 rolls about 30%% (tolerance %.2f)" % TOLERANCE)
	assert_almost_eq(float(medals) / ROLLS, 0.1, TOLERANCE,
		"weight 1 of 10 rolls about 10%% (tolerance %.2f)" % TOLERANCE)


func test_pity_guarantees_rare() -> void:
	var rng := _seeded(9)
	var roller := LootRoller.new([
		{"id": "capsule", "weight": 100.0, "rarity": "common"},
		{"id": "jackpot", "weight": 0.000001, "rarity": "rare"},
	], rng)
	roller.pity_threshold = 5
	for i in 5:
		assert_eq(roller.roll(), "capsule", "roll %d before pity stays common" % i)
	assert_eq(roller.roll(), "jackpot", "the roll after 5 misses is forced rare")
	assert_eq(roller.roll(), "capsule", "the pity counter resets after the guarantee")


func test_roll_is_deterministic_for_seed() -> void:
	var a := LootRoller.new(_weighted_entries(), _seeded(42))
	var b := LootRoller.new(_weighted_entries(), _seeded(42))
	assert_eq(a.roll_many(64), b.roll_many(64), "same seed and table replay the same rolls")
	var baseline := LootRoller.new(_weighted_entries(), _seeded(42))
	var other := LootRoller.new(_weighted_entries(), _seeded(43))
	assert_ne(other.roll_many(64), baseline.roll_many(64),
		"a different seed produces a different sequence")


func test_zero_weight_never_rolls() -> void:
	var rng := _seeded(3)
	var roller := LootRoller.new([
		{"id": "capsule", "weight": 1.0, "rarity": "common"},
		{"id": "dead_drop", "weight": 0.0, "rarity": "uncommon"},
		{"id": "cursed_drop", "weight": -5.0, "rarity": "rare"},
	], rng)
	roller.pity_threshold = 1
	for i in 100:
		assert_eq(roller.roll(), "capsule",
			"zero and negative weights never win, even through pity (roll %d)" % i)
	var empty := LootRoller.new([], _seeded(1))
	assert_eq(empty.roll(), "", "an empty table rolls nothing")
	assert_eq(empty.roll_many(3), ["", "", ""], "roll_many keeps the empty-table contract")
	var dead := LootRoller.new([
		{"id": "a", "weight": 0.0, "rarity": "common"},
		{"id": "b", "weight": 0.0, "rarity": "rare"},
	], _seeded(2))
	assert_eq(dead.roll(), "", "a table of only zero weights rolls nothing")


func _weighted_entries() -> Array:
	return [
		{"id": "capsule", "weight": 6.0, "rarity": "common"},
		{"id": "bomb", "weight": 3.0, "rarity": "uncommon"},
		{"id": "medal", "weight": 1.0, "rarity": "rare"},
	]


func _seeded(value: int) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = value
	return rng
