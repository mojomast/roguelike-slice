extends GutTest
## ENM-10: the Stalker drifts in from the right while steering its y towards
## the player, then fires a short aimed burst. Data only: the .tres drives
## every value.

const STALKER: EnemyDef = preload("res://data/enemies/stalker.tres")
const BURST: PatternDef = preload("res://data/patterns/stalker_burst.tres")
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


func _stalker(at: Vector2 = Vector2(1100, 300)) -> Entity:
	var e := EnemyFactory.build(STALKER, at)
	add_child_autofree(e)
	return e


func test_stalker_loads_and_builds() -> void:
	assert_eq(STALKER.id, &"stalker")
	assert_eq(STALKER.display_name, "Stalker")
	assert_false(STALKER.sprite_key.is_empty(), "the stalker names a sprite key")
	assert_almost_eq(STALKER.hp, 3.0, 0.001, "about three darts' worth of hp")
	assert_false(STALKER.patterns.is_empty(), "the stalker carries a burst pattern")
	assert_almost_eq(STALKER.fire_interval, 1.8, 0.001, "it fires about every 1.8 s")
	assert_almost_eq(STALKER.telegraph, 0.3, 0.001, "a short telegraph before each burst")
	assert_eq(STALKER.move.kind, MoveDef.Kind.HOMING_Y, "it steers its y at the player")
	assert_almost_eq(STALKER.move.velocity.x, -110.0, 1.0, "it drifts left slowly")
	assert_almost_eq(STALKER.move.homing_rate, 1.2, 0.001)

	var e := _stalker()
	assert_eq(e.def, STALKER)
	assert_eq(e.entity_id, &"stalker")
	assert_eq(e.team, Entity.Team.ENEMY)
	assert_eq(e.points, 200)

	var health := e.get_component(Health) as Health
	assert_not_null(health, "the stalker has health")
	assert_almost_eq(health.max_hp, 3.0, 0.001)
	var hitbox := e.get_component(Hitbox) as Hitbox
	assert_not_null(hitbox, "the stalker has a hitbox")
	assert_almost_eq(hitbox.radius, STALKER.hitbox_radius, 0.001)
	assert_not_null(e.get_component(Mover), "the stalker moves")
	assert_not_null(e.get_component(Emitter), "the stalker fires")


func test_stalker_tracks_player_y() -> void:
	var below := _stalker(Vector2(1100, 200))
	_world.player_pos = Vector2(200, 620)
	var start := below.position
	for i in 30:
		below.tick(DT, _world)

	assert_lt(below.position.x, start.x, "the stalker drifts left")
	assert_gt(below.position.y, start.y, "it steers down towards a player below")
	assert_lt(below.position.y, _world.player_pos.y, "it closes in gradually, not instantly")

	var above := _stalker(Vector2(1100, 620))
	_world.player_pos = Vector2(200, 100)
	var above_start := above.position
	for i in 30:
		above.tick(DT, _world)

	assert_lt(above.position.y, above_start.y, "it steers up towards a player above")
	assert_gt(above.position.y, _world.player_pos.y, "it closes in gradually, not instantly")


func test_stalker_fires_aimed_bursts() -> void:
	assert_eq(BURST.id, &"stalker_burst")
	assert_eq(BURST.count, 1, "one bullet per round")
	assert_true(BURST.aimed, "each round aims at the player")
	assert_almost_eq(BURST.speed, 260.0, 0.001)
	assert_eq(BURST.bursts, 3, "a three-round burst")
	assert_almost_eq(BURST.burst_gap, 0.08, 0.001, "rounds leave about 0.08 s apart")

	var e := _stalker(Vector2(1100, 360))
	_world.player_pos = Vector2(200, 420)
	var emitter := e.get_component(Emitter) as Emitter
	assert_not_null(emitter, "the stalker has an Emitter")
	assert_almost_eq(emitter.interval, 1.8, 0.001)
	assert_almost_eq(emitter.initial_delay, 0.9, 0.001)
	assert_almost_eq(emitter.telegraph, STALKER.telegraph, 0.001)

	# GDScript lambdas capture locals by value, so the clock lives in an Array.
	var clock := [0.0]
	var marks := []
	emitter.fired.connect(func(_p: PatternDef) -> void: marks.append(clock[0]))
	var max_ticks := int(ceil((STALKER.fire_delay + BURST.bursts * BURST.burst_gap + 0.5) / DT))
	for i in max_ticks:
		e.tick(DT, _world)
		clock[0] += DT
		if emitter.shots_fired >= BURST.bursts:
			break

	assert_eq(marks.size(), BURST.bursts, "the stalker fires three rounds")
	assert_eq(_field.count(BulletField.Team.ENEMY), BURST.bursts)
	for i in range(1, marks.size()):
		assert_almost_eq(float(marks[i]) - float(marks[i - 1]), BURST.burst_gap, 0.05,
			"rounds are spaced about 0.08 s apart")

	var pool := _field.pools[BulletField.Team.ENEMY]
	for i in _field.count(BulletField.Team.ENEMY):
		var velocity: Vector2 = pool.vel[i]
		assert_almost_eq(velocity.length(), BURST.speed, 1.0, "the burst keeps its speed")
		var to_player := (_world.player_pos - pool.pos[i]).normalized()
		assert_gt(velocity.normalized().dot(to_player), 0.999, "the round heads at the player")
