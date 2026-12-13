extends GutTest

const DT := 1.0 / 60.0
const EPSILON := 0.01
const START := Vector2(1000.0, 300.0)
const AMPLITUDE := 40.0


func _body(move: MoveDef, at: Vector2) -> Mover:
	var body: Node2D = add_child_autofree(Node2D.new())
	body.position = at
	var m := Mover.new()
	m.move = move
	body.add_child(m)
	return m


func _def(kind: int, v: Vector2) -> MoveDef:
	var d := MoveDef.new()
	d.kind = kind
	d.velocity = v
	return d


func test_zigzag_reverses_vertical_direction() -> void:
	var d := _def(MoveDef.Kind.ZIGZAG, Vector2(-100, 0))
	d.amplitude = AMPLITUDE
	d.frequency = 1.0
	var m := _body(d, START)
	var body := m.get_parent() as Node2D
	var world := WorldContext.new()
	for i in 14:
		m.tick(DT, world)
	var before := body.position.y
	m.tick(DT, world)
	var peak := body.position.y
	m.tick(DT, world)
	assert_gt(peak, before, "rises into the triangle peak")
	assert_almost_eq(peak, START.y + AMPLITUDE, EPSILON)
	assert_lt(body.position.y, peak, "reverses sharply after the peak")


func test_zigzag_stays_within_amplitude() -> void:
	var d := _def(MoveDef.Kind.ZIGZAG, Vector2(-100, 0))
	d.amplitude = AMPLITUDE
	d.frequency = 1.0
	var m := _body(d, START)
	var body := m.get_parent() as Node2D
	var world := WorldContext.new()
	var lowest := START.y
	var highest := START.y
	for i in 240:
		m.tick(DT, world)
		assert_true(absf(body.position.y - START.y) <= AMPLITUDE + EPSILON)
		lowest = minf(lowest, body.position.y)
		highest = maxf(highest, body.position.y)
	assert_almost_eq(lowest, START.y - AMPLITUDE, EPSILON, "reaches the lower extreme")
	assert_almost_eq(highest, START.y + AMPLITUDE, EPSILON, "reaches the upper extreme")
	assert_almost_eq(body.position.x, 600.0, EPSILON, "keeps flying left at velocity.x")


func test_orbit_circles_the_stop_point_then_leaves() -> void:
	var d := _def(MoveDef.Kind.ORBIT, Vector2(-300, 0))
	d.stop_x = 900.0
	d.amplitude = AMPLITUDE
	d.frequency = 0.5
	d.hold_time = 1.0
	d.exit_velocity = Vector2(-200, 50)
	var m := _body(d, START)
	var body := m.get_parent() as Node2D
	var world := WorldContext.new()
	var center := Vector2(d.stop_x, START.y)
	for i in 20:
		m.tick(DT, world)
	assert_almost_eq(body.position.x, d.stop_x, EPSILON, "flies in to stop_x")
	var lowest_x := body.position.x
	var highest_y := body.position.y
	for i in 60:
		m.tick(DT, world)
		assert_almost_eq(body.position.distance_to(center), AMPLITUDE, EPSILON,
			"orbits at the amplitude radius")
		lowest_x = minf(lowest_x, body.position.x)
		highest_y = maxf(highest_y, body.position.y)
	assert_almost_eq(lowest_x, center.x - AMPLITUDE, EPSILON, "reaches the far side")
	assert_almost_eq(highest_y, center.y + AMPLITUDE, EPSILON, "circles around the stop point")
	var orbit_end := body.position
	m.tick(DT, world)
	assert_almost_eq(body.position.x - orbit_end.x, d.exit_velocity.x * DT, EPSILON,
		"leaves at exit_velocity.x")
	assert_almost_eq(body.position.y - orbit_end.y, d.exit_velocity.y * DT, EPSILON,
		"leaves at exit_velocity.y")


func test_existing_kinds_keep_their_enum_values() -> void:
	assert_eq(MoveDef.Kind.LINEAR, 0)
	assert_eq(MoveDef.Kind.SINE, 1)
	assert_eq(MoveDef.Kind.HOMING_Y, 2)
	assert_eq(MoveDef.Kind.STOP_AND_GO, 3)
	assert_eq(MoveDef.Kind.SCROLL, 4)
	assert_eq(MoveDef.Kind.HOVER, 5)
	assert_eq(MoveDef.Kind.DASH, 6)
	assert_eq(MoveDef.Kind.ZIGZAG, 7, "ZIGZAG is appended after every existing kind")
	assert_eq(MoveDef.Kind.ORBIT, 8, "ORBIT is appended after ZIGZAG")
