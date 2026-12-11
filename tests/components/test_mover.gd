extends GutTest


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


func test_linear_moves_by_velocity() -> void:
	var m := _body(_def(MoveDef.Kind.LINEAR, Vector2(-100, 0)), Vector2(500, 300))
	for i in 60:
		m.tick(1.0 / 60.0, WorldContext.new())
	assert_almost_eq((m.get_parent() as Node2D).position.x, 400.0, 0.01)


func test_sine_mirror_flips_weave() -> void:
	var d := _def(MoveDef.Kind.SINE, Vector2(-100, 0))
	d.amplitude = 50.0
	d.frequency = 1.0
	var a := _body(d, Vector2(500, 300))
	var b := _body(d, Vector2(500, 300))
	b.mirror = true
	for i in 15:
		a.tick(1.0 / 60.0, WorldContext.new())
		b.tick(1.0 / 60.0, WorldContext.new())
	var ya := (a.get_parent() as Node2D).position.y - 300.0
	var yb := (b.get_parent() as Node2D).position.y - 300.0
	assert_almost_eq(ya, -yb, 0.01)


func test_stop_and_go_holds_then_exits() -> void:
	var d := _def(MoveDef.Kind.STOP_AND_GO, Vector2(-300, 0))
	d.stop_x = 900.0
	d.hold_time = 1.0
	d.exit_velocity = Vector2(-200, 0)
	var m := _body(d, Vector2(1000, 300))
	var body := m.get_parent() as Node2D
	for i in 30:
		m.tick(1.0 / 60.0, WorldContext.new())
	assert_almost_eq(body.position.x, 900.0, 0.01, "parked at stop_x")
	for i in 90:
		m.tick(1.0 / 60.0, WorldContext.new())
	assert_lt(body.position.x, 900.0, "left after the hold")
