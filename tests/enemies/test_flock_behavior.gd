extends GutTest
## BHV-3: boids-style steering for swarm enemies.
## FlockBehavior.step_all is pure: it returns new agent dictionaries and never
## touches the input array.

const DT := 1.0 / 60.0


func _agent(pos: Vector2, vel: Vector2 = Vector2.ZERO) -> Dictionary:
	return {"pos": pos, "vel": vel}


func test_flock_separates_and_cohesion_pulls() -> void:
	# Separation: two agents inside the separation radius push apart.
	var close: Array = [_agent(Vector2(100, 100)), _agent(Vector2(110, 100))]
	var sep_params := {
		"separation_weight": 1.0,
		"alignment_weight": 0.0,
		"cohesion_weight": 0.0,
		"seek_weight": 0.0,
		"separation_radius": 40.0,
	}
	var sep_out: Array = FlockBehavior.step_all(close, Vector2.ZERO, sep_params, 0.1)
	var sep_before: float = (close[0]["pos"] as Vector2).distance_to(close[1]["pos"])
	var sep_after: float = (sep_out[0]["pos"] as Vector2).distance_to(sep_out[1]["pos"])
	assert_gt(sep_after, sep_before, "separation pushes close agents apart")

	# Cohesion: neighbours outside separation range steer toward each other.
	var spread: Array = [_agent(Vector2(0, 0)), _agent(Vector2(60, 0))]
	var coh_params := {
		"separation_weight": 0.0,
		"alignment_weight": 0.0,
		"cohesion_weight": 1.0,
		"seek_weight": 0.0,
		"separation_radius": 10.0,
		"neighbor_radius": 200.0,
	}
	var coh_out: Array = FlockBehavior.step_all(spread, Vector2.ZERO, coh_params, 0.1)
	var coh_before: float = (spread[0]["pos"] as Vector2).distance_to(spread[1]["pos"])
	var coh_after: float = (coh_out[0]["pos"] as Vector2).distance_to(coh_out[1]["pos"])
	assert_lt(coh_after, coh_before, "cohesion pulls neighbours together")


func test_flock_respects_max_speed() -> void:
	var agents: Array = [
		_agent(Vector2(0, 0), Vector2(10000, 0)),
		_agent(Vector2(40, 0), Vector2(-9000, 4000)),
	]
	var params := {
		"max_speed": 50.0,
		"seek_weight": 1.0,
		"separation_weight": 1.0,
		"alignment_weight": 1.0,
		"cohesion_weight": 1.0,
	}
	var out: Array = FlockBehavior.step_all(agents, Vector2(500, 0), params, DT)
	assert_eq(out.size(), agents.size(), "every agent steps once")
	for i in out.size():
		var vel: Vector2 = out[i]["vel"]
		assert_lte(vel.length(), 50.0 + 0.001, "speed is capped at max_speed")
	assert_almost_eq((out[0]["vel"] as Vector2).length(), 50.0, 0.01,
		"an overspeeding agent is clamped to exactly max_speed")


func test_flock_is_deterministic() -> void:
	var agents: Array = []
	for i in 8:
		agents.append(_agent(Vector2(i * 13.0, (i % 3) * 21.0),
			Vector2((i % 5) - 2.0, 1.0)))
	var params := {"bounds": Rect2(0, 0, 800, 600)}
	var first: Array = FlockBehavior.step_all(agents, Vector2(400, 300), params, DT)
	var second: Array = FlockBehavior.step_all(agents, Vector2(400, 300), params, DT)
	assert_eq(first.size(), second.size(), "same agent count each run")
	for i in first.size():
		var first_pos: Vector2 = first[i]["pos"]
		var second_pos: Vector2 = second[i]["pos"]
		var first_vel: Vector2 = first[i]["vel"]
		var second_vel: Vector2 = second[i]["vel"]
		assert_eq(first_pos, second_pos, "positions are reproducible")
		assert_eq(first_vel, second_vel, "velocities are reproducible")

	# The input dictionaries must never be mutated by a step.
	for i in agents.size():
		var pos: Vector2 = agents[i]["pos"]
		var vel: Vector2 = agents[i]["vel"]
		assert_eq(pos, Vector2(i * 13.0, (i % 3) * 21.0), "input position untouched")
		assert_eq(vel, Vector2((i % 5) - 2.0, 1.0), "input velocity untouched")


func test_empty_and_single_agent() -> void:
	var empty: Array = FlockBehavior.step_all([], Vector2.ZERO, {}, DT)
	assert_eq(empty.size(), 0, "no agents produce no steps")

	# With every steering weight off, a lone agent just drifts on its velocity.
	var single: Array = [_agent(Vector2(5, 5), Vector2(10, 0))]
	var still := {
		"separation_weight": 0.0,
		"alignment_weight": 0.0,
		"cohesion_weight": 0.0,
		"seek_weight": 0.0,
	}
	var out: Array = FlockBehavior.step_all(single, Vector2(100, 100), still, 0.5)
	assert_eq(out.size(), 1, "one agent steps once")
	var moved: Vector2 = out[0]["pos"]
	assert_almost_eq(moved.x, 10.0, 0.001, "position advances by vel * dt")
	assert_almost_eq(moved.y, 5.0, 0.001, "no lateral drift without steering")
	var unchanged: Vector2 = single[0]["pos"]
	assert_eq(unchanged, Vector2(5, 5), "the input is left untouched")

	# Swarms larger than MAX_AGENTS are clamped to the cap.
	var many: Array = []
	for i in FlockBehavior.MAX_AGENTS + 10:
		many.append(_agent(Vector2(i, 0)))
	var clamped: Array = FlockBehavior.step_all(many, Vector2.ZERO, {}, DT)
	assert_eq(clamped.size(), FlockBehavior.MAX_AGENTS, "agent count is capped")
