extends GutTest
## Contract tests for the pure typing approach paths. Every test drives the
## math directly: no nodes, no input and no rendering.

const TARGET := Vector2(640.0, 360.0)
const SPAWN := Vector2(120.0, 620.0)


func _make(
		id: StringName,
		p_spawn: Vector2 = SPAWN,
		p_target: Vector2 = TARGET,
		p_seed: int = 0) -> TypingApproach:
	var approach: TypingApproach = TypingApproach.create(id)
	assert_not_null(approach, "%s approach exists" % id)
	if approach == null:
		return null
	approach.setup(p_spawn, p_target, p_seed)
	return approach


func _all_ids() -> Array[StringName]:
	return [&"lanes", &"lattice", &"veins", &"panels", &"hex"]


func _samples(approach: TypingApproach, times: Array[float]) -> Array[Vector2]:
	var out: Array[Vector2] = []
	for t in times:
		out.append(approach.position_at(t))
	return out


func _is_hex_centre(point: Vector2, centre: Vector2) -> bool:
	var relative: Vector2 = point - centre
	var size: float = ApproachHex.HEX
	var q: float = (sqrt(3.0) / 3.0 * relative.x - relative.y / 3.0) / size
	var r: float = (2.0 / 3.0 * relative.y) / size
	var rq: float = roundf(q)
	var rr: float = roundf(r)
	var snapped := Vector2(
		size * sqrt(3.0) * (rq + rr * 0.5),
		size * 1.5 * rr)
	return snapped.distance_to(relative) < 0.001


func test_factory_builds_all_five_and_rejects_unknown() -> void:
	assert_true(TypingApproach.create(&"lanes") is ApproachLanes)
	assert_true(TypingApproach.create(&"lattice") is ApproachLattice)
	assert_true(TypingApproach.create(&"veins") is ApproachVeins)
	assert_true(TypingApproach.create(&"panels") is ApproachPanels)
	assert_true(TypingApproach.create(&"hex") is ApproachHex)
	assert_null(TypingApproach.create(&"spiral"), "unknown ids build nothing")
	assert_null(TypingApproach.create(&""), "an empty id builds nothing")


func test_every_approach_starts_at_spawn_and_arrives_at_target() -> void:
	for id in _all_ids():
		var approach := _make(id)
		var start: Vector2 = approach.position_at(0.0)
		assert_eq(start, approach.spawn, "%s starts at its path spawn" % id)
		assert_eq(approach.position_at(-2.0), start, "%s clamps negative time" % id)
		if id != &"lanes" and id != &"hex":
			assert_eq(start, SPAWN, "%s keeps the raw spawn" % id)
		var duration: float = approach.travel_time()
		assert_true(duration <= TypingApproach.MAX_TRAVEL_TIME, "%s finishes in time" % id)
		assert_true(approach.arrived(duration), "%s arrives by travel_time" % id)
		var final: Vector2 = approach.position_at(duration + 5.0)
		assert_almost_eq(final.x, TARGET.x, 0.05, "%s ends on the target x" % id)
		assert_almost_eq(final.y, TARGET.y, 0.05, "%s ends on the target y" % id)


func test_distance_never_increases_for_any_approach() -> void:
	for id in _all_ids():
		var approach := _make(id)
		var duration: float = minf(approach.travel_time() + 1.0, 20.0)
		var previous: float = approach.distance_left(0.0)
		var t := 0.0
		while t <= duration:
			var current: float = approach.distance_left(t)
			assert_true(current <= previous + 0.01,
				"%s distances do not rise at t=%.3f (%.4f > %.4f)" % [id, t, current, previous])
			previous = current
			t += 1.0 / 120.0


func test_same_seed_same_path_different_seed_differs() -> void:
	var times: Array[float] = [0.1, 0.3, 0.6, 1.0, 1.5, 2.2]
	for id in [&"lattice", &"veins"]:
		var first := _make(id, SPAWN, TARGET, 0)
		var same := _make(id, SPAWN, TARGET, 0)
		assert_eq(_samples(first, times), _samples(same, times),
			"%s paths are reproducible from the seed" % id)
		var differs := false
		for candidate in range(1, 24):
			var other := _make(id, SPAWN, TARGET, candidate)
			if _samples(first, times) != _samples(other, times):
				differs = true
				break
		assert_true(differs, "%s paths depend on the seed" % id)


func test_speed_mult_scales_travel_time() -> void:
	var slow := _make(&"lanes")
	var fast := _make(&"lanes")
	fast.speed_mult = 3.0
	assert_gt(slow.travel_time(), fast.travel_time(), "a higher multiplier is faster")
	assert_almost_eq(slow.travel_time(), fast.travel_time() * 3.0, 0.05,
		"travel time scales inversely with the multiplier")
	assert_gt(slow.distance_left(0.5), fast.distance_left(0.5),
		"the faster path has covered more ground at the same time")


func test_lanes_spawn_on_one_of_eight_spokes() -> void:
	var approach := _make(&"lanes", Vector2(123.0, 47.0), Vector2.ZERO, 0)
	var start: Vector2 = approach.position_at(0.0)
	var offset: Vector2 = start - approach.target
	assert_gt(offset.length(), 0.0, "the spawn is not on the target")
	var nearest_cross := INF
	for k in ApproachLanes.SPOKES:
		var spoke: Vector2 = Vector2.from_angle(TAU * float(k) / float(ApproachLanes.SPOKES))
		nearest_cross = minf(nearest_cross, absf(spoke.cross(offset)))
	assert_true(nearest_cross < 0.001, "the spawn lies on one of the eight spokes")
	var spokes: float = offset.angle() / (TAU / float(ApproachLanes.SPOKES))
	assert_almost_eq(spokes, roundf(spokes), 0.001, "the spoke angle is a multiple of 45 degrees")
	assert_true(start.distance_to(approach.target) <= Vector2(123.0, 47.0).length(),
		"projection never moves the spawn farther out")


func test_lattice_moves_axis_aligned() -> void:
	var approach := _make(&"lattice", Vector2(90.0, 70.0), Vector2(452.0, 333.0), 3)
	var points: PackedVector2Array = approach.waypoints()
	assert_gt(points.size(), 2, "the staircase has corners")
	assert_eq(points[0], approach.spawn, "the staircase starts at the spawn")
	for i in range(1, points.size()):
		var delta: Vector2 = points[i] - points[i - 1]
		var axis_aligned: bool = absf(delta.x) <= 0.0001 or absf(delta.y) <= 0.0001
		assert_true(axis_aligned, "leg %d is locked to one axis" % i)
		assert_true(absf(delta.x) <= ApproachLattice.LEG + 0.0001, "leg %d is not too long" % i)
		assert_true(absf(delta.y) <= ApproachLattice.LEG + 0.0001, "leg %d is not too tall" % i)
	var last: Vector2 = points[points.size() - 1]
	assert_almost_eq(last.x, approach.target.x, 0.0001, "the staircase ends on the target x")
	assert_almost_eq(last.y, approach.target.y, 0.0001, "the staircase ends on the target y")


func test_hex_hops_land_on_grid_points() -> void:
	var approach := _make(&"hex", Vector2(41.0, 88.0), TARGET, 7)
	var points: PackedVector2Array = approach.waypoints()
	assert_gt(points.size(), 1, "the hex path has hops")
	for point in points:
		assert_true(_is_hex_centre(point, approach.target), "waypoints sit on cell centres")
	for i in points.size():
		var landed: Vector2 = approach.position_at(float(i) * ApproachHex.HOP)
		assert_true(_is_hex_centre(landed, approach.target),
			"hop %d lands on a cell centre" % i)


func test_veins_surge_but_stay_monotonic() -> void:
	var approach := _make(&"veins", Vector2(80.0, 600.0), TARGET, 0)
	var previous: float = approach.distance_left(0.0)
	var dt := 1.0 / 240.0
	for i in 720:
		var t: float = float(i) * dt
		var current: float = approach.distance_left(t)
		assert_true(current <= previous + 0.001, "veins never back away at t=%.3f" % t)
		previous = current
	var fast_t: float = ApproachVeins.PERIOD * 0.25
	var slow_t: float = ApproachVeins.PERIOD * 0.75
	var epsilon := 0.02
	var fast_step: float = approach.position_at(fast_t + epsilon).distance_to(
		approach.position_at(fast_t))
	var slow_step: float = approach.position_at(slow_t + epsilon).distance_to(
		approach.position_at(slow_t))
	assert_gt(fast_step, slow_step * 1.5, "the heartbeat noticeably speeds the path up")


func test_panels_rest_between_hops() -> void:
	var approach := _make(&"panels")
	var hop: float = ApproachPanels.HOP
	var rest_start: float = hop * 0.7
	var rest_end: float = hop * 0.95
	var first_a: Vector2 = approach.position_at(rest_start)
	var first_b: Vector2 = approach.position_at(rest_end)
	assert_almost_eq(first_a.distance_to(first_b), 0.0, 0.001, "hop zero rests at its end")
	var second_a: Vector2 = approach.position_at(hop + rest_start)
	var second_b: Vector2 = approach.position_at(hop + rest_end)
	assert_almost_eq(second_a.distance_to(second_b), 0.0, 0.001, "hop one rests at its end")
	assert_gt(approach.position_at(hop * 0.1).distance_to(approach.position_at(hop * 0.5)),
		1.0, "the moving part of a hop actually moves")
