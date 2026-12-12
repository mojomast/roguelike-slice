extends GutTest
## ENM-6: the Lancer is an ordinary EnemyDef with the new MoveDef.Kind.DASH.
## It flies in to stop_x like STOP_AND_GO, telegraphs for dash_delay, locks
## onto the player's position and then charges in a straight line.

const LANCER: EnemyDef = preload("res://data/enemies/lancer.tres")
const DT := 1.0 / 60.0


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


func test_dash_kind_telegraphs_then_charges() -> void:
	var d := _def(MoveDef.Kind.DASH, Vector2(-300, 0))
	d.stop_x = 900.0
	d.dash_delay = 0.6
	d.dash_speed = 700.0
	var world := WorldContext.new()
	world.player_pos = Vector2(200, 600)

	var m := _body(d, Vector2(1000, 300))
	var body := m.get_parent() as Node2D

	for i in 20:
		m.tick(DT, world)
	assert_almost_eq(body.position.x, d.stop_x, 0.01, "flies in to stop_x")
	var parked := body.position

	# Hold for less than dash_delay: still parked, showing the telegraph.
	for i in 20:
		m.tick(DT, world)
	assert_almost_eq(body.position.x, parked.x, 0.01, "telegraphs at stop_x")
	assert_almost_eq(body.position.y, parked.y, 0.01, "holds its line while charging up")

	# Finish the hold and charge. The direction locks to the player at that
	# instant, not to wherever the player moves afterwards.
	for i in 40:
		m.tick(DT, world)
	var expected := (world.player_pos - parked).normalized()
	var moved := body.position - parked
	assert_gt(moved.length(), 100.0, "charged away from stop_x")
	assert_gt(moved.normalized().dot(expected), 0.999, "charges straight at the locked point")
	assert_almost_eq(absf(moved.x * expected.y - moved.y * expected.x), 0.0, 0.01,
		"the dash is a straight line")

	var before := body.position
	m.tick(DT, world)
	var step := (body.position - before).length()
	assert_almost_eq(step, d.dash_speed * DT, 0.01, "charges at dash_speed")


func test_existing_move_kinds_unchanged() -> void:
	assert_eq(MoveDef.Kind.LINEAR, 0)
	assert_eq(MoveDef.Kind.SINE, 1)
	assert_eq(MoveDef.Kind.HOMING_Y, 2)
	assert_eq(MoveDef.Kind.STOP_AND_GO, 3)
	assert_eq(MoveDef.Kind.SCROLL, 4)
	assert_eq(MoveDef.Kind.HOVER, 5)
	assert_eq(MoveDef.Kind.DASH, 6, "DASH was appended, not inserted")

	var world := WorldContext.new()

	var linear := _body(_def(MoveDef.Kind.LINEAR, Vector2(-100, 0)), Vector2(500, 300))
	for i in 60:
		linear.tick(DT, world)
	assert_almost_eq((linear.get_parent() as Node2D).position.x, 400.0, 0.01, "LINEAR")

	var sine_def := _def(MoveDef.Kind.SINE, Vector2(-100, 0))
	sine_def.amplitude = 50.0
	sine_def.frequency = 1.0
	var sine := _body(sine_def, Vector2(500, 300))
	for i in 15:
		sine.tick(DT, world)
	assert_almost_eq((sine.get_parent() as Node2D).position.x, 475.0, 0.01, "SINE x")
	assert_ne((sine.get_parent() as Node2D).position.y, 300.0, "SINE weaves")

	world.player_pos = Vector2(200, 500)
	var homing := _body(_def(MoveDef.Kind.HOMING_Y, Vector2(-100, 0)), Vector2(500, 300))
	for i in 60:
		homing.tick(DT, world)
	assert_almost_eq((homing.get_parent() as Node2D).position.x, 400.0, 0.01, "HOMING_Y x")
	assert_almost_eq((homing.get_parent() as Node2D).position.y, 390.0, 0.01, "HOMING_Y steers y")

	var stop_def := _def(MoveDef.Kind.STOP_AND_GO, Vector2(-300, 0))
	stop_def.stop_x = 900.0
	stop_def.hold_time = 1.0
	stop_def.exit_velocity = Vector2(-200, 0)
	var stop := _body(stop_def, Vector2(1000, 300))
	for i in 30:
		stop.tick(DT, world)
	assert_almost_eq((stop.get_parent() as Node2D).position.x, 900.0, 0.01, "STOP_AND_GO parks")
	for i in 90:
		stop.tick(DT, world)
	assert_lt((stop.get_parent() as Node2D).position.x, 900.0, "STOP_AND_GO exits")

	var scroll := _body(_def(MoveDef.Kind.SCROLL, Vector2(-10, 0)), Vector2(500, 300))
	for i in 60:
		scroll.tick(DT, world)
	assert_almost_eq((scroll.get_parent() as Node2D).position.x, 400.0, 0.01, "SCROLL rides the terrain")

	var hover_def := _def(MoveDef.Kind.HOVER, Vector2(-300, 0))
	hover_def.stop_x = 900.0
	hover_def.amplitude = 60.0
	hover_def.frequency = 1.2
	var hover := _body(hover_def, Vector2(1000, 300))
	for i in 20:
		hover.tick(DT, world)
	assert_almost_eq((hover.get_parent() as Node2D).position.x, 900.0, 0.01, "HOVER parks")
	var hover_y := (hover.get_parent() as Node2D).position.y
	for i in 10:
		hover.tick(DT, world)
	assert_ne((hover.get_parent() as Node2D).position.y, hover_y, "HOVER still weaves")


func test_lancer_loads_and_builds() -> void:
	assert_eq(LANCER.id, &"lancer")
	assert_eq(LANCER.display_name, "Lancer")
	assert_false(LANCER.sprite_key.is_empty(), "the lancer names a sprite key")
	assert_almost_eq(LANCER.hp, 1.5, 0.001, "about 1.5x a dart")
	assert_gt(LANCER.points, 100, "the lancer is worth more than a dart")
	assert_almost_eq(LANCER.hitbox_radius, 14.0, 0.001)
	assert_true(LANCER.patterns.is_empty(), "the lancer carries no bullets")
	assert_not_null(LANCER.move, "the lancer moves")
	assert_eq(LANCER.move.kind, MoveDef.Kind.DASH)
	assert_almost_eq(LANCER.move.dash_delay, 0.6, 0.001)
	assert_almost_eq(LANCER.move.dash_speed, 700.0, 0.001)
	assert_gt(LANCER.move.stop_x, 640.0, "it stops on the right side")

	var e := EnemyFactory.build(LANCER, Vector2(1000, 300))
	add_child_autofree(e)
	assert_eq(e.def, LANCER)
	assert_eq(e.entity_id, &"lancer")
	assert_eq(e.team, Entity.Team.ENEMY)
	assert_eq(e.points, LANCER.points)

	var health := e.get_component(Health) as Health
	assert_not_null(health, "lancer has health")
	assert_almost_eq(health.max_hp, 1.5, 0.001)
	var hitbox := e.get_component(Hitbox) as Hitbox
	assert_not_null(hitbox, "lancer has a hitbox")
	assert_almost_eq(hitbox.radius, 14.0, 0.001)
	assert_not_null(e.get_component(Mover), "lancer moves")
	assert_null(e.get_component(Emitter), "a bulletless lancer has no emitter")
	assert_null(e.get_component(DropOnDeath), "the lancer drops nothing")
