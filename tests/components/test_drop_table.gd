extends GutTest


func test_zero_chance_never_drops_and_bonus_can_force() -> void:
	var t := DropTable.new()
	t.chance = 0.0
	var rng := SeededRng.new(1)
	for i in 50:
		assert_eq(t.roll(rng), &"")
	for i in 20:
		assert_eq(t.roll(rng, 1.0), &"capsule")
