extends GutTest


func test_same_seed_same_sequence() -> void:
	var a := SeededRng.new(42)
	var b := SeededRng.new(42)
	for i in 20:
		assert_eq(a.randi_range(0, 1000), b.randi_range(0, 1000))


func test_derive_is_stable_and_salt_sensitive() -> void:
	assert_eq(SeededRng.derive(7, "draft"), SeededRng.derive(7, "draft"))
	assert_ne(SeededRng.derive(7, "draft"), SeededRng.derive(7, "sector:0"))


func test_child_streams_are_independent() -> void:
	var root := SeededRng.new(5)
	var c1 := root.child("director")
	root.randf()
	var c2 := SeededRng.new(5).child("director")
	assert_eq(c1.randi_range(0, 99999), c2.randi_range(0, 99999))


func test_weighted_pick_respects_zero_weight() -> void:
	var rng := SeededRng.new(3)
	for i in 50:
		assert_eq(rng.weighted_pick(["a", "b"], [0.0, 1.0]), "b")
