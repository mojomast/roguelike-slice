extends GutTest


func test_same_seed_same_layout() -> void:
	var a := ArenaGenerator.generate(1234, 2, 3)
	var b := ArenaGenerator.generate(1234, 2, 3)
	assert_eq(a.walls.keys(), b.walls.keys())
	assert_eq(a.enemy_spawns, b.enemy_spawns)


func test_different_seeds_differ() -> void:
	var a := ArenaGenerator.generate(1, 2, 0)
	var b := ArenaGenerator.generate(2, 2, 0)
	assert_ne(a.walls.keys(), b.walls.keys())


func test_every_free_cell_is_reachable() -> void:
	for s in range(1, 40):
		var layout := ArenaGenerator.generate(s, s % 5, 2)
		var reach := ArenaGenerator.flood_fill(layout, layout.snake_spawn)
		assert_eq(reach.size(), layout.free_cells().size(), "seed %d has unreachable cells" % s)


func test_spawn_row_ahead_is_clear() -> void:
	for s in range(1, 40):
		var layout := ArenaGenerator.generate(s, 4, 4)
		for x in range(layout.snake_spawn.x - 3, layout.size.x):
			assert_false(layout.is_wall(Vector2i(x, layout.snake_spawn.y)), "seed %d blocks spawn row" % s)


func test_wall_density_is_capped() -> void:
	for s in range(1, 40):
		var layout := ArenaGenerator.generate(s, 4, 0)
		var cap := int(layout.size.x * layout.size.y * ArenaGenerator.MAX_WALL_FRACTION)
		# Filled pockets may add a few cells beyond the stamped cap.
		assert_lt(layout.walls.size(), cap + 12, "seed %d too dense" % s)


func test_later_rounds_have_more_walls_on_average() -> void:
	var early := 0
	var late := 0
	for s in range(1, 30):
		early += ArenaGenerator.generate(s, 0, 0).walls.size()
		late += ArenaGenerator.generate(s, 4, 0).walls.size()
	assert_gt(late, early)


func test_enemy_spawns_far_from_snake_and_on_free_cells() -> void:
	for s in range(1, 30):
		var layout := ArenaGenerator.generate(s, 3, 3)
		assert_eq(layout.enemy_spawns.size(), 3, "seed %d" % s)
		for c in layout.enemy_spawns:
			assert_false(layout.is_wall(c))
			assert_gte(GridMetrics.manhattan(c, layout.snake_spawn), ArenaGenerator.MIN_ENEMY_DISTANCE)


func test_layout_is_symmetric_before_pocket_fill() -> void:
	var layout := ArenaGenerator.generate(77, 1, 0)
	var mirrored := 0
	for c: Vector2i in layout.walls:
		if layout.is_wall(Vector2i(layout.size.x - 1 - c.x, layout.size.y - 1 - c.y)):
			mirrored += 1
	assert_gt(float(mirrored) / max(1, layout.walls.size()), 0.8)
