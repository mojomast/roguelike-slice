extends GutTest
## ENM-12: the Hornet reuses MoveDef.Kind.DASH and, while it holds at stop_x
## before the charge, sprays one aimed five-bullet fan. Data only.

const HORNET: EnemyDef = preload("res://data/enemies/hornet.tres")
const SPRAY: PatternDef = preload("res://data/patterns/hornet_spray.tres")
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
	_world.player_pos = Vector2(600, 700)


func after_each() -> void:
	_field.dispose()
	_field.free()
	_combat.dispose()


func _hornet(at: Vector2 = Vector2(1000, 300)) -> Entity:
	var e := EnemyFactory.build(HORNET, at)
	add_child_autofree(e)
	return e


func test_hornet_loads_and_builds() -> void:
	assert_eq(HORNET.id, &"hornet")
	assert_eq(HORNET.display_name, "Hornet")
	assert_false(HORNET.sprite_key.is_empty(), "the hornet names a sprite key")
	assert_almost_eq(HORNET.hp, 2.0, 0.001, "about 2x a dart")
	assert_gt(HORNET.points, 200, "the hornet is worth more than a lancer")
	assert_almost_eq(HORNET.hitbox_radius, 14.0, 0.001)
	assert_eq(HORNET.patterns.size(), 1, "the hornet carries one spray")
	assert_eq(HORNET.patterns[0], SPRAY)
	assert_not_null(HORNET.move, "the hornet moves")
	assert_eq(HORNET.move.kind, MoveDef.Kind.DASH)
	assert_almost_eq(HORNET.move.dash_delay, 0.9, 0.001)
	assert_almost_eq(HORNET.move.dash_speed, 720.0, 0.001)
	assert_gt(HORNET.move.stop_x, 640.0, "it stops on the right side")

	assert_eq(SPRAY.id, &"hornet_spray")
	assert_eq(SPRAY.shape, PatternDef.Shape.FAN, "a fan, not a ring")
	assert_eq(SPRAY.count, 5, "five bullets")
	assert_almost_eq(SPRAY.spread_deg, 40.0, 0.001)
	assert_almost_eq(SPRAY.speed, 220.0, 0.001)
	assert_true(SPRAY.aimed, "the spray aims at the player")

	var e := _hornet()
	assert_eq(e.def, HORNET)
	assert_eq(e.entity_id, &"hornet")
	assert_eq(e.team, Entity.Team.ENEMY)
	assert_eq(e.points, HORNET.points)

	var health := e.get_component(Health) as Health
	assert_not_null(health, "hornet has health")
	assert_almost_eq(health.max_hp, 2.0, 0.001)
	var hitbox := e.get_component(Hitbox) as Hitbox
	assert_not_null(hitbox, "hornet has a hitbox")
	assert_almost_eq(hitbox.radius, 14.0, 0.001)
	assert_not_null(e.get_component(Mover), "hornet moves")
	assert_not_null(e.get_component(Emitter), "hornet sprays")
	assert_null(e.get_component(DropOnDeath), "the hornet drops nothing")


func test_hornet_dashes_like_a_lancer() -> void:
	var e := _hornet()
	var world := WorldContext.new()
	world.player_pos = Vector2(200, 600)

	for i in 25:
		e.tick(DT, world)
	assert_almost_eq(e.position.x, HORNET.move.stop_x, 0.01, "flies in to stop_x")
	var parked := e.position

	for i in 20:
		e.tick(DT, world)
	assert_almost_eq(e.position.x, parked.x, 0.01, "telegraphs at stop_x")
	assert_almost_eq(e.position.y, parked.y, 0.01, "holds its line while charging up")

	for i in 60:
		e.tick(DT, world)
	var expected := (world.player_pos - parked).normalized()
	var moved := e.position - parked
	assert_gt(moved.length(), 100.0, "charged away from stop_x")
	assert_gt(moved.normalized().dot(expected), 0.999, "charges straight at the locked point")
	assert_almost_eq(absf(moved.x * expected.y - moved.y * expected.x), 0.0, 0.01,
		"the dash is a straight line")

	var before := e.position
	e.tick(DT, world)
	var step := (e.position - before).length()
	assert_almost_eq(step, HORNET.move.dash_speed * DT, 0.01, "charges at dash_speed")


func test_hornet_sprays_before_its_dash() -> void:
	var e := _hornet()
	var emitter := e.get_component(Emitter) as Emitter
	assert_not_null(emitter, "hornet has an Emitter")
	assert_eq(emitter.patterns.size(), 1)
	assert_eq(emitter.patterns[0], SPRAY)

	var fired_at: Array[Vector2] = []
	emitter.fired.connect(func(_pattern: PatternDef) -> void: fired_at.append(e.position))
	var max_ticks := int(ceil((HORNET.fire_delay + 0.2) / DT))
	for i in max_ticks:
		e.tick(DT, _world)
		if emitter.shots_fired > 0:
			break

	assert_eq(emitter.shots_fired, 1, "one volley before the dash")
	assert_eq(fired_at.size(), 1)
	assert_almost_eq(fired_at[0].x, HORNET.move.stop_x, 0.01, "sprays while parked")
	assert_eq(_field.count(BulletField.Team.ENEMY), 5, "a five-bullet fan")

	var pool := _field.pools[BulletField.Team.ENEMY]
	var origin := fired_at[0]
	var base := rad_to_deg((_world.player_pos - origin).angle())
	var deltas: Array[float] = []
	for i in _field.count(BulletField.Team.ENEMY):
		var v: Vector2 = pool.vel[i]
		assert_almost_eq(v.length(), SPRAY.speed, 0.001, "keeps the spray speed")
		deltas.append(wrapf(rad_to_deg(v.angle()) - base, -180.0, 180.0))
	deltas.sort()
	assert_almost_eq(deltas[0], -SPRAY.spread_deg * 0.5, 0.001, "left edge of the fan")
	assert_almost_eq(deltas[deltas.size() - 1], SPRAY.spread_deg * 0.5, 0.001, "right edge of the fan")
	assert_almost_eq(deltas[2], 0.0, 0.001, "the middle bullet aims at the player")

	var after_fire := e.position
	for i in int(ceil(HORNET.move.dash_delay / DT)):
		e.tick(DT, _world)
	assert_gt((e.position - after_fire).length(), 50.0, "the dash follows the spray")
