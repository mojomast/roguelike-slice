extends GutTest
## PICK-1: Raiden-style medal chain and opt-in medal drops.


func test_medal_value_climbs_when_chained() -> void:
	var chain := MedalChain.new()
	var paid: Array[int] = []
	for i in 8:
		paid.append(chain.collect())
	assert_eq(paid, [100, 200, 500, 1000, 2000, 5000, 5000, 5000],
		"each medal pays the next value and the last one repeats")


func test_missing_a_medal_resets_value() -> void:
	var chain := MedalChain.new()
	assert_eq(chain.collect(), 100)
	assert_eq(chain.collect(), 200)
	chain.miss()
	assert_eq(chain.collect(), 100, "a medal lost off-screen restarts the chain")


func test_drop_tables_without_medals_unchanged() -> void:
	var table := DropTable.new()
	table.chance = 0.35
	assert_eq(table.medal_chance, 0.0, "medals are opt-in")
	var actual := SeededRng.new(11)
	var reference := SeededRng.new(11)
	for i in 200:
		var expected: StringName = &""
		if reference.chance(0.35):
			expected = reference.weighted_pick([&"capsule"], [1.0])
		assert_eq(table.roll(actual), expected,
			"a table without medals keeps the old rolls and RNG stream")
