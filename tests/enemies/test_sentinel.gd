extends GutTest
## ENM-16: the Sentinel is a heavy mini-gunship. It flies to the right third,
## holds there in a slow weave for about 7 s, then leaves while firing aimed
## three-way volleys after a short telegraph. Data only: the .tres files drive
## every value. HOVER never exits, so the dive uses STOP_AND_GO with a long hold.

const SENTINEL: EnemyDef = preload("res://data/enemies/sentinel.tres")
const TRIPLE: PatternDef = preload("res://data/patterns/sentinel_triple.tres")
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


func _sentinel(at: Vector2 = Vector2(1200, 360)) -> Entity:
	var e := EnemyFactory.build(SENTINEL, at)
	add_child_autofree(e)
	return e


func test_sentinel_loads_and_builds() -> void:
	assert_eq(SENTINEL.id, &"sentinel")
	assert_eq(SENTINEL.display_name, "Sentinel")
	assert_false(SENTINEL.sprite_key.is_empty(), "the sentinel names a sprite key")
	assert_almost_eq(SENTINEL.hp, 8.0, 0.001, "about eight darts' worth of hp")
	assert_gt(SENTINEL.points, 250, "it is worth a high score")
	assert_false(SENTINEL.patterns.is_empty(), "the sentinel carries a triple pattern")
	assert_almost_eq(SENTINEL.fire_interval, 1.4, 0.001, "it fires about every 1.4 s")
	assert_gt(SENTINEL.telegraph, 0.0, "a short telegraph before each volley")
	assert_lt(SENTINEL.telegraph, SENTINEL.fire_interval, "the telegraph is short")
	assert_eq(SENTINEL.move.kind, MoveDef.Kind.STOP_AND_GO, "it flies to a stop and leaves")
	assert_gt(SENTINEL.move.stop_x, _world.bounds.size.x * 2.0 / 3.0,
		"it parks in the right third")
	assert_almost_eq(SENTINEL.move.hold_time, 7.0, 0.001, "it holds for about 7 s")

	var e := _sentinel()
	assert_eq(e.def, SENTINEL)
	assert_eq(e.entity_id, &"sentinel")
	assert_eq(e.team, Entity.Team.ENEMY)
	assert_eq(e.points, SENTINEL.points)

	var health := e.get_component(Health) as Health
	assert_not_null(health, "the sentinel has health")
	assert_almost_eq(health.max_hp, 8.0, 0.001)
	var hitbox := e.get_component(Hitbox) as Hitbox
	assert_not_null(hitbox, "the sentinel has a hitbox")
	assert_almost_eq(hitbox.radius, SENTINEL.hitbox_radius, 0.001)
	assert_not_null(e.get_component(Mover), "the sentinel moves")
	assert_not_null(e.get_component(Emitter), "the sentinel fires")


func test_sentinel_hovers_in_place() -> void:
	var e := _sentinel(Vector2(1200, 360))
	var mover := e.get_component(Mover) as Mover
	assert_not_null(mover, "the sentinel has a Mover")
	assert_eq(mover.move.kind, MoveDef.Kind.STOP_AND_GO)

	for i in 300:
		e.tick(DT, _world)
		if e.position.x <= SENTINEL.move.stop_x + 0.5:
			break
	assert_almost_eq(e.position.x, SENTINEL.move.stop_x, 1.0,
		"it parks at its stop_x in the right third")
	assert_true(_world.on_screen(e.position, 0.0), "it parks fully on screen")

	var lo := e.position.y
	var hi := e.position.y
	for i in int(5.0 / DT):
		e.tick(DT, _world)
		lo = minf(lo, e.position.y)
		hi = maxf(hi, e.position.y)
	assert_almost_eq(e.position.x, SENTINEL.move.stop_x, 1.0,
		"it holds its parking spot for the long hold")
	assert_gt(hi - lo, 10.0, "it weaves slowly while hovering")

	for i in int(3.5 / DT):
		e.tick(DT, _world)
	assert_lt(e.position.x, SENTINEL.move.stop_x - 100.0,
		"after the hold it leaves to the left")


func test_sentinel_fires_aimed_triples() -> void:
	assert_eq(TRIPLE.id, &"sentinel_triple")
	assert_eq(TRIPLE.count, 3, "three bullets per volley")
	assert_eq(TRIPLE.shape, PatternDef.Shape.FAN, "the volley is a fan")
	assert_true(TRIPLE.aimed, "each volley aims at the player")
	assert_almost_eq(TRIPLE.spread_deg, 30.0, 0.001, "about 15 degrees between neighbours")
	assert_almost_eq(TRIPLE.speed, 230.0, 0.001)

	var e := _sentinel(Vector2(SENTINEL.move.stop_x, 360))
	var emitter := e.get_component(Emitter) as Emitter
	assert_not_null(emitter, "the sentinel has an Emitter")
	assert_almost_eq(emitter.interval, SENTINEL.fire_interval, 0.001)
	assert_almost_eq(emitter.initial_delay, SENTINEL.fire_delay, 0.001)
	assert_almost_eq(emitter.telegraph, SENTINEL.telegraph, 0.001)

	# GDScript lambdas capture locals by value, so the clock lives in an Array.
	var clock := [0.0]
	var marks := []
	emitter.telegraphed.connect(func() -> void: marks.append(clock[0]))
	var max_ticks := int(ceil((SENTINEL.fire_delay + SENTINEL.telegraph + 0.5) / DT))
	for i in max_ticks:
		e.tick(DT, _world)
		clock[0] += DT
		if emitter.shots_fired > 0:
			break

	assert_eq(marks.size(), 1, "the sentinel telegraphs once before firing")
	assert_gt(emitter.shots_fired, 0, "the sentinel fires after the telegraph")
	assert_almost_eq(clock[0] - float(marks[0]), SENTINEL.telegraph, 0.06,
		"the telegraph lasts about half a second")
	assert_eq(_field.count(BulletField.Team.ENEMY), TRIPLE.count,
		"the first volley is a three-way shot")

	var pool := _field.pools[BulletField.Team.ENEMY]
	var base := rad_to_deg((_world.player_pos - pool.pos[0]).angle())
	var deltas := []
	for i in TRIPLE.count:
		var velocity: Vector2 = pool.vel[i]
		assert_almost_eq(velocity.length(), TRIPLE.speed, 1.0, "the volley keeps its speed")
		deltas.append(wrapf(rad_to_deg(velocity.angle()) - base, -180.0, 180.0))
	deltas.sort()
	assert_almost_eq(float(deltas[0]), -15.0, 0.5, "left bullet sits 15 degrees off aim")
	assert_almost_eq(float(deltas[1]), 0.0, 0.5, "middle bullet heads at the player")
	assert_almost_eq(float(deltas[2]), 15.0, 0.5, "right bullet sits 15 degrees off aim")

	var first_fire: float = clock[0]
	var spawned_before := _field.spawned_total
	for i in int(ceil((SENTINEL.fire_interval + 0.5) / DT)):
		e.tick(DT, _world)
		clock[0] += DT
		if emitter.shots_fired > 1:
			break
	assert_eq(emitter.shots_fired, 2, "the sentinel fires a second volley")
	assert_eq(_field.spawned_total - spawned_before, TRIPLE.count,
		"the second volley is another three-way shot")
	assert_almost_eq(clock[0] - first_fire, SENTINEL.fire_interval, 0.1,
		"volleys are about 1.4 s apart")
