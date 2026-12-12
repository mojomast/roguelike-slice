extends GutTest
## ENM-9: the Pulsar parks in the right third, telegraphs, then fires a full
## ring of slow bullets every couple of seconds before leaving. Data only: the
## .tres files drive every value.

const PULSAR: EnemyDef = preload("res://data/enemies/pulsar.tres")
const RING: PatternDef = preload("res://data/patterns/pulsar_ring.tres")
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


func _pulsar(at: Vector2 = Vector2(1000, 360)) -> Entity:
	var e := EnemyFactory.build(PULSAR, at)
	add_child_autofree(e)
	return e


func test_pulsar_loads_and_builds() -> void:
	assert_eq(PULSAR.id, &"pulsar")
	assert_eq(PULSAR.display_name, "Pulsar")
	assert_almost_eq(PULSAR.hp, 5.0, 0.001, "about 5x a dart's 1 hp")
	assert_gt(PULSAR.points, 100, "it is worth more than a dart")
	assert_false(PULSAR.sprite_key.is_empty(), "the pulsar names a sprite key")
	assert_false(PULSAR.patterns.is_empty(), "the pulsar carries a ring pattern")
	assert_eq(PULSAR.move.kind, MoveDef.Kind.STOP_AND_GO, "it flies to a stop")
	assert_gt(PULSAR.move.stop_x, _world.bounds.size.x * 2.0 / 3.0,
		"it parks in the right third")
	assert_almost_eq(PULSAR.move.hold_time, 6.0, 0.001, "it holds for about 6 s")

	var e := _pulsar()
	assert_eq(e.def, PULSAR)
	assert_eq(e.entity_id, &"pulsar")
	assert_eq(e.team, Entity.Team.ENEMY)
	assert_eq(e.points, PULSAR.points)

	var health := e.get_component(Health) as Health
	assert_not_null(health, "pulsar has health")
	assert_almost_eq(health.max_hp, PULSAR.hp, 0.001)
	var hitbox := e.get_component(Hitbox) as Hitbox
	assert_not_null(hitbox, "pulsar has a hitbox")
	assert_almost_eq(hitbox.radius, PULSAR.hitbox_radius, 0.001)
	assert_not_null(e.get_component(Mover), "pulsar moves")
	assert_not_null(e.get_component(Emitter), "pulsar fires")


func test_pulsar_fires_full_rings() -> void:
	assert_eq(RING.id, &"pulsar_ring")
	assert_eq(RING.shape, PatternDef.Shape.RING, "the volley is a full ring")
	assert_eq(RING.count, 16, "16 bullets cover 360 degrees")
	assert_almost_eq(RING.speed, 140.0, 0.001, "the ring is slow")
	assert_lt(RING.speed, PatternDef.new().speed, "slower than the default bullet")
	assert_not_null(RING.bullet, "the ring names its bullet")

	var e := _pulsar()
	var emitter := e.get_component(Emitter) as Emitter
	assert_not_null(emitter, "pulsar has an Emitter")
	assert_almost_eq(emitter.interval, PULSAR.fire_interval, 0.001)
	assert_almost_eq(emitter.telegraph, PULSAR.telegraph, 0.001)
	assert_gt(emitter.telegraph, 0.0, "a glow telegraphs each ring")

	var clock := [0.0]
	var marks := []
	emitter.telegraphed.connect(func() -> void: marks.append(clock[0]))

	var spawned_before := _field.spawned_total
	for i in int(ceil((PULSAR.fire_delay + 1.0) / DT)):
		e.tick(DT, _world)
		clock[0] += DT
		if emitter.shots_fired > 0:
			break
	assert_eq(emitter.shots_fired, 1, "the pulsar fires after its delay")
	assert_eq(_field.spawned_total - spawned_before, RING.count,
		"the first volley is a full 16-bullet ring")
	assert_eq(marks.size(), 1, "the ring is telegraphed before it fires")

	var first_fire: float = clock[0]
	spawned_before = _field.spawned_total
	for i in int(ceil((PULSAR.fire_interval + 0.5) / DT)):
		e.tick(DT, _world)
		clock[0] += DT
		if emitter.shots_fired > 1:
			break
	assert_eq(emitter.shots_fired, 2, "the pulsar fires a second ring")
	assert_eq(_field.spawned_total - spawned_before, RING.count,
		"the second volley is another full ring")
	assert_almost_eq(clock[0] - first_fire, PULSAR.fire_interval, 0.1,
		"rings are about 2.2 s apart")


func test_pulsar_parks_on_screen() -> void:
	var e := _pulsar(Vector2(1200, 360))
	var mover := e.get_component(Mover) as Mover
	assert_not_null(mover, "pulsar has a Mover")
	assert_eq(mover.move.kind, MoveDef.Kind.STOP_AND_GO)

	for i in 300:
		e.tick(DT, _world)
		if e.position.x <= PULSAR.move.stop_x + 0.5:
			break
	assert_almost_eq(e.position.x, PULSAR.move.stop_x, 1.0,
		"it parks at its stop_x in the right third")

	for i in int(5.0 / DT):
		e.tick(DT, _world)
	assert_almost_eq(e.position.x, PULSAR.move.stop_x, 1.0,
		"it holds its parking spot for the long hold")
	assert_true(_world.on_screen(e.position, 0.0), "it parks fully on screen")

	for i in int(2.5 / DT):
		e.tick(DT, _world)
	assert_lt(e.position.x, PULSAR.move.stop_x - 100.0,
		"after the hold it leaves to the left")
