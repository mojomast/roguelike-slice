extends GutTest

const F := preload("res://tests/helpers/sim_factory.gd")


func test_snake_starts_with_three_segments_facing_right() -> void:
	var sim := F.make_sim(F.empty_layout())
	assert_eq(sim.snake, [Vector2i(4, 4), Vector2i(3, 4), Vector2i(2, 4)] as Array[Vector2i])
	assert_eq(sim.foods.size(), 1)


func test_step_moves_forward_without_growing() -> void:
	var sim := F.make_sim(F.empty_layout())
	F.place_food(sim, Vector2i(0, 0))
	sim.step()
	assert_eq(sim.head(), Vector2i(5, 4))
	assert_eq(sim.snake.size(), 3)


func test_reverse_turn_is_ignored() -> void:
	var sim := F.make_sim(F.empty_layout())
	F.place_food(sim, Vector2i(0, 0))
	sim.queue_turn(Vector2i.LEFT)
	sim.step()
	assert_eq(sim.head(), Vector2i(5, 4))


func test_turn_queue_allows_quick_double_turn() -> void:
	var sim := F.make_sim(F.empty_layout())
	F.place_food(sim, Vector2i(0, 0))
	sim.queue_turn(Vector2i.UP)
	sim.queue_turn(Vector2i.LEFT)
	sim.step()
	sim.step()
	assert_eq(sim.head(), Vector2i(3, 3))


func test_eating_scores_chips_times_mult_and_grows() -> void:
	var sim := F.make_sim(F.empty_layout())
	F.place_food(sim, Vector2i(5, 4))
	var events := sim.step()
	var ev := F.find_event(events, "food_eaten")
	assert_eq(ev.chips, 10)
	assert_eq(ev.mult, 1)
	assert_eq(ev.points, 10)
	assert_eq(sim.score, 10)
	sim.step()
	assert_eq(sim.snake.size(), 4)
	assert_eq(sim.foods.size(), 1, "a new fruit spawns")


func test_combo_increases_mult_within_window() -> void:
	var sim := F.make_sim(F.empty_layout())
	F.place_food(sim, Vector2i(5, 4))
	sim.step()
	F.place_food(sim, Vector2i(6, 4))
	var ev := F.find_event(sim.step(), "food_eaten")
	assert_eq(ev.combo, 1)
	assert_eq(ev.mult, 2)


func test_golden_food_multiplies_mult() -> void:
	var sim := F.make_sim(F.empty_layout())
	F.place_food(sim, Vector2i(5, 4), true)
	var ev := F.find_event(sim.step(), "food_eaten")
	assert_eq(ev.mult, 3)
	assert_true(ev.golden)


func test_chips_per_segment_uses_length() -> void:
	var sim := F.make_sim(F.empty_layout(), {"chips_per_segment": 2})
	F.place_food(sim, Vector2i(5, 4))
	var ev := F.find_event(sim.step(), "food_eaten")
	assert_eq(ev.chips, 10 + 2 * 3)


func test_hitting_edge_kills_without_wrap() -> void:
	var sim := F.make_sim(F.empty_layout())
	F.place_food(sim, Vector2i(0, 0))
	for i in 7:
		sim.step()
	assert_eq(sim.head(), Vector2i(11, 4))
	var events := sim.step()
	assert_false(sim.alive)
	assert_eq(sim.death_reason, "edge")
	assert_has(F.event_types(events), "snake_died")


func test_wraparound_rule_wraps_instead_of_dying() -> void:
	var sim := F.make_sim(F.empty_layout(), {"wrap_edges": true})
	F.place_food(sim, Vector2i(0, 0))
	for i in 8:
		sim.step()
	assert_true(sim.alive)
	assert_eq(sim.head(), Vector2i(0, 4))
	assert_true(sim.wrapped_last_step)


func test_wall_kills() -> void:
	var layout := F.empty_layout()
	layout.walls[Vector2i(6, 4)] = true
	var sim := F.make_sim(layout)
	F.place_food(sim, Vector2i(0, 0))
	sim.step()
	sim.step()
	assert_false(sim.alive)
	assert_eq(sim.death_reason, "wall")


func test_ghost_charge_shatters_wall_once() -> void:
	var layout := F.empty_layout()
	layout.walls[Vector2i(6, 4)] = true
	layout.walls[Vector2i(8, 4)] = true
	var sim := F.make_sim(layout, {"ghost_charges": 1})
	F.place_food(sim, Vector2i(0, 0))
	sim.step()
	var events := sim.step()
	assert_true(sim.alive)
	assert_has(F.event_types(events), "ghost_used")
	assert_has(F.event_types(events), "wall_shattered")
	assert_false(sim.is_wall(Vector2i(6, 4)))
	sim.step()
	sim.step()
	assert_false(sim.alive, "only one charge")


func _long_snake_sim(effects: Dictionary) -> RoundSim:
	var sim := F.make_sim(F.empty_layout(Vector2i(12, 8), Vector2i(6, 4)), effects)
	F.place_food(sim, Vector2i(0, 0))
	sim.snake = [Vector2i(6, 4), Vector2i(5, 4), Vector2i(4, 4), Vector2i(3, 4), Vector2i(2, 4), Vector2i(1, 4)] as Array[Vector2i]
	sim.queue_turn(Vector2i.UP)
	sim.queue_turn(Vector2i.LEFT)
	sim.queue_turn(Vector2i.DOWN)
	sim.step()
	sim.step()
	return sim


func test_self_bite_kills_by_default() -> void:
	var sim := _long_snake_sim({})
	sim.step()
	assert_false(sim.alive)
	assert_eq(sim.death_reason, "self")


func test_ouroboros_rule_cuts_tail_and_scores() -> void:
	var sim := _long_snake_sim({"self_bite_cuts": true})
	var events := sim.step()
	assert_true(sim.alive)
	var ev := F.find_event(events, "tail_cut")
	assert_gt(ev.segments, 0)
	assert_gt(sim.score, 0)
	assert_eq(sim.head(), Vector2i(5, 4))
	assert_eq(sim.snake.count(sim.head()), 1, "no overlapping segments")


func test_moving_into_tail_cell_is_safe() -> void:
	var sim := F.make_sim(F.empty_layout())
	F.place_food(sim, Vector2i(0, 0))
	sim.snake = [Vector2i(4, 4), Vector2i(4, 5), Vector2i(5, 5), Vector2i(5, 4)] as Array[Vector2i]
	sim.dir = Vector2i.UP
	sim.queue_turn(Vector2i.RIGHT)
	sim.step()
	assert_true(sim.alive)


func test_food_count_rule_spawns_multiple() -> void:
	var sim := F.make_sim(F.empty_layout(), {"food_count": 2})
	assert_eq(sim.foods.size(), 3)


func test_golden_every_marks_nth_food() -> void:
	var sim := F.make_sim(F.empty_layout(), {"golden_every": 2})
	assert_false(sim.foods[0].golden)
	F.place_food(sim, Vector2i(5, 4))
	sim.foods_spawned = 1
	sim.step()
	assert_true(sim.foods[0].golden)


func test_shed_skin_never_grows() -> void:
	var sim := F.make_sim(F.empty_layout(), {"grow_per_food": -1})
	F.place_food(sim, Vector2i(5, 4))
	sim.step()
	sim.step()
	sim.step()
	assert_eq(sim.snake.size(), 3)


func test_explosion_destroys_nearby_walls() -> void:
	var layout := F.empty_layout()
	layout.walls[Vector2i(6, 3)] = true
	layout.walls[Vector2i(9, 1)] = true
	var sim := F.make_sim(layout, {"explode_radius": 1})
	F.place_food(sim, Vector2i(5, 4))
	var events := sim.step()
	assert_has(F.event_types(events), "explosion")
	assert_false(sim.is_wall(Vector2i(6, 3)))
	assert_true(sim.is_wall(Vector2i(9, 1)))


func test_magnet_pulls_food_toward_head() -> void:
	var sim := F.make_sim(F.empty_layout(), {"magnet_radius": 5})
	F.place_food(sim, Vector2i(5, 1))
	sim.step()
	assert_eq(sim.foods[0].cell, Vector2i(5, 2))


func test_enemy_reaching_head_kills() -> void:
	var sim := F.make_sim(F.empty_layout())
	F.place_food(sim, Vector2i(0, 0))
	sim.enemies = [Enemy.new(Enemy.Kind.CHASER, Vector2i(6, 4), Vector2i.LEFT, 1)] as Array[Enemy]
	sim.step()
	assert_false(sim.alive)
	assert_eq(sim.death_reason, "enemy")


func test_venom_tail_kills_adjacent_enemy() -> void:
	var sim := F.make_sim(F.empty_layout(), {"venom_tail": true})
	F.place_food(sim, Vector2i(0, 0))
	sim.enemies = [Enemy.new(Enemy.Kind.PATROLLER, Vector2i(3, 6), Vector2i.UP, 1)] as Array[Enemy]
	var events := sim.step()
	assert_has(F.event_types(events), "enemy_killed")
	assert_eq(sim.enemies.size(), 0)
	assert_eq(sim.kills, 1)


func test_simulation_is_deterministic() -> void:
	var runs := []
	for k in 2:
		var layout := ArenaGenerator.generate(99, 2, 2)
		var sim := RoundSim.new(layout, RuleSet.new(), 555, 2, 8.0)
		var trace := []
		for i in 200:
			if not sim.alive:
				break
			sim.queue_turn(Autopilot.choose_dir(sim))
			sim.step()
			trace.append(sim.head())
		runs.append([trace, sim.score])
	assert_eq(runs[0], runs[1])


func test_dead_snake_does_not_step() -> void:
	var sim := F.make_sim(F.empty_layout())
	sim.alive = false
	assert_eq(sim.step().size(), 0)
	assert_eq(sim.tick_count, 0)
