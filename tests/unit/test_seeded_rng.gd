extends GutTest


func test_same_seed_same_sequence() -> void:
	var a := SeededRng.new(42)
	var b := SeededRng.new(42)
	for i in 50:
		assert_eq(a.randi_range(0, 1000), b.randi_range(0, 1000))


func test_different_seeds_diverge() -> void:
	var a := SeededRng.new(1)
	var b := SeededRng.new(2)
	var same := 0
	for i in 50:
		if a.randi_range(0, 1000000) == b.randi_range(0, 1000000):
			same += 1
	assert_lt(same, 3)


func test_derive_is_stable_and_salted() -> void:
	assert_eq(SeededRng.derive(7, "arena:1"), SeededRng.derive(7, "arena:1"))
	assert_ne(SeededRng.derive(7, "arena:1"), SeededRng.derive(7, "arena:2"))
	assert_gte(SeededRng.derive(7, "x"), 0)


func test_shuffled_is_permutation_and_does_not_mutate() -> void:
	var items := [1, 2, 3, 4, 5, 6, 7, 8]
	var out := SeededRng.new(3).shuffled(items)
	assert_eq(items, [1, 2, 3, 4, 5, 6, 7, 8])
	var sorted := out.duplicate()
	sorted.sort()
	assert_eq(sorted, items)


func test_weighted_pick_respects_zero_weight() -> void:
	var rng := SeededRng.new(9)
	for i in 100:
		assert_eq(rng.weighted_pick(["a", "b"], [0.0, 1.0]), "b")


func test_pick_empty_returns_null() -> void:
	assert_null(SeededRng.new(1).pick([]))
