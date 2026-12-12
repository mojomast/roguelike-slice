extends GutTest
## ENM-3: the sniper flies in, parks at the right edge, telegraphs, then
## fires one fast aimed shot. Data only: the .tres drives every value.

const SNIPER: EnemyDef = preload("res://data/enemies/sniper.tres")
const SHOT: PatternDef = preload("res://data/patterns/sniper_shot.tres")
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


func _sniper(at: Vector2 = Vector2(1100, 300)) -> Entity:
	var e := EnemyFactory.build(SNIPER, at)
	add_child_autofree(e)
	return e


func test_sniper_loads_and_builds() -> void:
	assert_eq(SNIPER.id, &"sniper")
	assert_eq(SNIPER.display_name, "Sniper")
	assert_almost_eq(SNIPER.telegraph, 0.8, 0.001)
	assert_false(SNIPER.patterns.is_empty(), "the sniper carries a shot pattern")
	assert_eq(SNIPER.move.kind, MoveDef.Kind.STOP_AND_GO, "it flies to a stop")
	assert_gt(SNIPER.move.stop_x, _world.bounds.size.x * 0.5, "it parks on the right side")

	var e := _sniper()
	assert_eq(e.def, SNIPER)
	assert_eq(e.entity_id, &"sniper")
	assert_eq(e.team, Entity.Team.ENEMY)
	assert_eq(e.points, 250)

	var health := e.get_component(Health) as Health
	assert_not_null(health, "sniper has health")
	assert_almost_eq(health.max_hp, 6.0, 0.001)
	var hitbox := e.get_component(Hitbox) as Hitbox
	assert_not_null(hitbox, "sniper has a hitbox")
	assert_almost_eq(hitbox.radius, 14.0, 0.001)
	assert_not_null(e.get_component(Mover), "sniper moves")
	assert_not_null(e.get_component(Emitter), "sniper fires")
	assert_not_null(e.get_component(DropOnDeath), "sniper drops like the turret")
	assert_false(SNIPER.sprite_key.is_empty(), "sniper names a sprite key")


func test_sniper_telegraphs_before_firing() -> void:
	var e := _sniper()
	var emitter := e.get_component(Emitter) as Emitter
	assert_not_null(emitter, "sniper has an Emitter")
	assert_almost_eq(emitter.interval, 2.4, 0.001)
	assert_almost_eq(emitter.telegraph, SNIPER.telegraph, 0.001)
	assert_eq(emitter.patterns.size(), 1)

	# GDScript lambdas capture locals by value, so the clock lives in an Array.
	var clock := [0.0]
	var marks := []
	emitter.telegraphed.connect(func() -> void: marks.append(clock[0]))
	var max_ticks := int(ceil((SNIPER.fire_delay + SNIPER.telegraph + 0.5) / DT))
	for i in max_ticks:
		e.tick(DT, _world)
		clock[0] += DT
		if emitter.shots_fired > 0:
			break

	assert_eq(marks.size(), 1, "the sniper telegraphs once before firing")
	assert_gt(emitter.shots_fired, 0, "the sniper fires after the telegraph")
	assert_almost_eq(clock[0] - float(marks[0]), SNIPER.telegraph, 0.05,
		"the telegraph lasts about 0.8 s")
	assert_eq(_field.count(BulletField.Team.ENEMY), 1, "one bullet per volley")


func test_sniper_shot_is_aimed_and_fast() -> void:
	assert_eq(SHOT.id, &"sniper_shot")
	assert_eq(SHOT.count, 1, "a sniper volley is one bullet")
	assert_true(SHOT.aimed, "the shot aims at the player")
	assert_gt(SHOT.speed, 500.0)
	assert_lt(SHOT.speed, 560.0)

	var origin := Vector2(1120, 300)
	var target := Vector2(200, 520)
	var fired := PatternRunner.fire(SHOT, _field, BulletField.Team.ENEMY, origin, target)
	assert_eq(fired, 1)
	assert_eq(_field.count(BulletField.Team.ENEMY), 1)

	var pool := _field.pools[BulletField.Team.ENEMY]
	var velocity := pool.vel[0]
	assert_almost_eq(velocity.length(), SHOT.speed, 0.001, "the shot keeps its speed")
	var to_player := (target - origin).normalized()
	assert_gt(velocity.normalized().dot(to_player), 0.999, "the shot heads at the player")
