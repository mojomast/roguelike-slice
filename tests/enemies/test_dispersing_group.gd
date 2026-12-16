extends GutTest


func test_seeded_safe_spawn_and_regroup_despite_continuous_hits() -> void:
	var player := Vector2(120, 160)
	var group := DispersingGroup.new(37, player, player)
	var initial := group.positions(0)
	assert_eq(initial, DispersingGroup.new(37, player, player).positions(0))
	assert_ne(initial, DispersingGroup.new(38, player, player).positions(0))
	for point in initial:
		assert_gt(player.distance_to(point), 16.0 + DispersingGroup.DEF.hitbox_radius)
	group.attacked(0)
	var wide := group.positions(24)
	assert_gt(wide[0].distance_to(wide[3]), initial[0].distance_to(initial[3]))
	for tick in range(1, 100):
		group.attacked(tick)
		assert_lte(group.positions(tick)[0].distance_to(group.positions(tick - 1)[0]), 3.0)
	assert_eq(group.positions(100), initial)
