extends GutTest
## ENM-15: the Orbiter parks, holds for about five seconds while firing a
## slowly rotating four-way cross of short bursts, then leaves. Data only:
## the .tres files drive every value.

const ORBITER: EnemyDef = preload("res://data/enemies/orbiter.tres")
const CROSS: PatternDef = preload("res://data/patterns/orbiter_cross.tres")
const DT := 1.0 / 60.0

var _combat: CombatSpace
var _field: BulletField
var _world: WorldContext


func before_each() -> void:
	_combat = CombatSpace.new()
	_field = BulletField.new()
	_field.setup(_combat)
	_world = WorldContext.new()
	_world.bullets = _field
	_world.player_pos = Vector2(200, 360)


func after_each() -> void:
	_field.dispose()
	_field.free()
	_combat.dispose()


func _orbiter(at: Vector2 = Vector2(1100, 360)) -> Entity:
	var e := EnemyFactory.build(ORBITER, at)
	add_child_autofree(e)
	return e


func _base_angle(pool: BulletPool, slot: int) -> float:
	return fposmod(rad_to_deg(pool.vel[slot].angle()), 360.0)


func _assert_cross(pool: BulletPool, start: int) -> void:
	var base := _base_angle(pool, start)
	for i in CROSS.count:
		var angle := _base_angle(pool, start + i)
		assert_almost_eq(fposmod(angle - base, 360.0), 90.0 * i, 0.5,
			"stream %d is 90 degrees from stream 0" % i)
		assert_almost_eq(pool.vel[start + i].length(), CROSS.speed, 1.0,
			"stream %d keeps its speed" % i)


func test_orbiter_loads_and_builds() -> void:
	assert_eq(ORBITER.id, &"orbiter")
	assert_eq(ORBITER.display_name, "Orbiter")
	assert_false(ORBITER.sprite_key.is_empty(), "the orbiter names a sprite key")
	assert_almost_eq(ORBITER.hp, 4.0, 0.001, "about four darts' worth of hp")
	assert_gte(ORBITER.points, 800, "it is worth a good score")
	assert_false(ORBITER.patterns.is_empty(), "the orbiter carries a cross pattern")
	assert_eq(ORBITER.move.kind, MoveDef.Kind.STOP_AND_GO, "it flies to a stop")
	assert_gt(ORBITER.move.stop_x, _world.bounds.size.x * 2.0 / 3.0,
		"it parks in the right third")
	assert_almost_eq(ORBITER.move.hold_time, 5.0, 0.001, "it holds for about 5 s")

	var e := _orbiter()
	assert_eq(e.def, ORBITER)
	assert_eq(e.entity_id, &"orbiter")
	assert_eq(e.team, Entity.Team.ENEMY)
	assert_eq(e.points, ORBITER.points)

	var health := e.get_component(Health) as Health
	assert_not_null(health, "the orbiter has health")
	assert_almost_eq(health.max_hp, ORBITER.hp, 0.001)
	var hitbox := e.get_component(Hitbox) as Hitbox
	assert_not_null(hitbox, "the orbiter has a hitbox")
	assert_almost_eq(hitbox.radius, ORBITER.hitbox_radius, 0.001)
	assert_not_null(e.get_component(Mover), "the orbiter moves")
	assert_not_null(e.get_component(Emitter), "the orbiter fires")


func test_orbiter_fires_rotating_cross() -> void:
	assert_eq(CROSS.id, &"orbiter_cross")
	assert_eq(CROSS.shape, PatternDef.Shape.RING, "four streams make a cross")
	assert_eq(CROSS.count, 4, "a four-way cross")
	assert_almost_eq(CROSS.speed, 180.0, 0.001, "the streams are about 180 px/s")
	assert_gt(CROSS.spin_deg, 0.0, "each volley turns the cross")
	assert_eq(CROSS.bursts, 2, "each stream is a short burst")
	var period := ORBITER.fire_interval + CROSS.burst_gap * (CROSS.bursts - 1)
	assert_almost_eq(CROSS.spin_deg * CROSS.bursts / period, 40.0, 5.0,
		"the cross turns about 40 degrees per second")

	var e := _orbiter()
	var emitter := e.get_component(Emitter) as Emitter
	assert_not_null(emitter, "the orbiter has an Emitter")
	assert_almost_eq(emitter.interval, ORBITER.fire_interval, 0.001)

	var clock := [0.0]
	var marks := []
	emitter.fired.connect(func(_p: PatternDef) -> void: marks.append(clock[0]))
	var first_volleys := CROSS.bursts
	var max_ticks := int(ceil((ORBITER.fire_delay + first_volleys * CROSS.burst_gap + 0.5) / DT))
	for i in max_ticks:
		e.tick(DT, _world)
		clock[0] += DT
		if emitter.shots_fired >= first_volleys:
			break

	assert_eq(emitter.shots_fired, first_volleys, "the orbiter fires the short burst")
	assert_eq(_field.count(BulletField.Team.ENEMY), CROSS.count * first_volleys,
		"every volley is a four-way cross")
	for i in range(1, marks.size()):
		assert_almost_eq(float(marks[i]) - float(marks[i - 1]), CROSS.burst_gap, 0.02,
			"bursts leave about 0.05 s apart")

	var pool := _field.pools[BulletField.Team.ENEMY]
	_assert_cross(pool, 0)
	_assert_cross(pool, CROSS.count)
	var first_base := _base_angle(pool, 0)
	var second_base := _base_angle(pool, CROSS.count)
	assert_almost_eq(fposmod(second_base - first_base, 360.0), CROSS.spin_deg, 0.5,
		"the second volley turned the cross")

	var spin_before := emitter.spin
	var spawned_before := _field.spawned_total
	for i in int(2.0 / DT):
		e.tick(DT, _world)
		if emitter.spin >= spin_before + 2.0 * CROSS.spin_deg:
			break
	assert_almost_eq(emitter.spin, spin_before + CROSS.spin_deg * CROSS.bursts, 0.001,
		"the next trigger adds bursts * spin_deg to the heading")
	assert_eq(_field.spawned_total - spawned_before, CROSS.count * CROSS.bursts,
		"the next trigger fires another full cross")

	var next_base := _base_angle(pool, first_volleys * CROSS.count)
	assert_almost_eq(fposmod(next_base - first_base, 360.0), CROSS.spin_deg * CROSS.bursts,
		0.5, "the next trigger is rotated about 16 degrees")


func test_orbiter_leaves_after_holding() -> void:
	var e := _orbiter(Vector2(1200, 360))
	var mover := e.get_component(Mover) as Mover
	assert_not_null(mover, "the orbiter has a Mover")
	assert_eq(mover.move.kind, MoveDef.Kind.STOP_AND_GO)

	for i in 300:
		e.tick(DT, _world)
		if e.position.x <= ORBITER.move.stop_x + 0.5:
			break
	assert_almost_eq(e.position.x, ORBITER.move.stop_x, 1.0,
		"it parks at its stop_x in the right third")

	for i in int(4.0 / DT):
		e.tick(DT, _world)
	assert_almost_eq(e.position.x, ORBITER.move.stop_x, 1.0,
		"it holds its parking spot during the long hold")
	assert_true(_world.on_screen(e.position, 0.0), "it parks fully on screen")

	for i in int(2.5 / DT):
		e.tick(DT, _world)
	assert_lt(e.position.x, ORBITER.move.stop_x - 100.0,
		"after the hold it leaves to the left")
