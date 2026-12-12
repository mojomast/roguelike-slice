extends GutTest
## ENM-L4A: three data-only level 4 enemies. The Rubber Drone bounces in a
## sine and fires an aimed pair, the Ink Blot drifts left and spits a narrow
## three-bullet spread, and the Windup Toy marches left then dashes once with
## no bullets. None of them is wired into a stage.

const RUBBER: EnemyDef = preload("res://data/enemies/rubber_drone.tres")
const INK: EnemyDef = preload("res://data/enemies/ink_blot.tres")
const WINDUP: EnemyDef = preload("res://data/enemies/windup_toy.tres")
const RUBBER_SHOT: PatternDef = preload("res://data/patterns/rubber_drone_shot.tres")
const INK_SHOT: PatternDef = preload("res://data/patterns/ink_blot_shot.tres")
const DART: EnemyDef = preload("res://data/enemies/dart.tres")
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


func _rubber(at: Vector2 = Vector2(1000, 300)) -> Entity:
	var e := EnemyFactory.build(RUBBER, at)
	add_child_autofree(e)
	return e


func _ink(at: Vector2 = Vector2(1000, 360)) -> Entity:
	var e := EnemyFactory.build(INK, at)
	add_child_autofree(e)
	return e


func _windup(at: Vector2 = Vector2(1100, 300)) -> Entity:
	var e := EnemyFactory.build(WINDUP, at)
	add_child_autofree(e)
	return e


func test_level4_a_enemies_load_and_build() -> void:
	assert_eq(RUBBER.id, &"rubber_drone")
	assert_eq(INK.id, &"ink_blot")
	assert_eq(WINDUP.id, &"windup_toy")
	for def: EnemyDef in [RUBBER, INK, WINDUP]:
		assert_false(def.display_name.is_empty(), "%s names itself" % def.id)
		assert_false(def.sprite_key.is_empty(), "%s names a sprite key" % def.id)
		assert_gt(def.points, 0, "%s scores" % def.id)
		assert_not_null(def.move, "%s moves" % def.id)

	assert_almost_eq(RUBBER.hp, 1.3 * DART.hp, 0.001, "about 1.3 darts' hp")
	assert_almost_eq(INK.hp, 2.0 * DART.hp, 0.001, "about 2 darts' hp")
	assert_almost_eq(WINDUP.hp, 2.5 * DART.hp, 0.001, "about 2.5 darts' hp")

	assert_eq(RUBBER.patterns, [RUBBER_SHOT], "the rubber drone carries its pair")
	assert_eq(INK.patterns, [INK_SHOT], "the ink blot carries its spread")
	assert_true(WINDUP.patterns.is_empty(), "the windup toy carries no bullets")
	assert_null(WINDUP.death_pattern, "the windup toy does not burst on death")

	var rubber := _rubber()
	var ink := _ink()
	var windup := _windup()
	for e: Entity in [rubber, ink, windup]:
		assert_eq(e.team, Entity.Team.ENEMY)
		assert_not_null(e.health(), "%s has health" % e.entity_id)
		assert_not_null(e.get_component(Hitbox), "%s has a hitbox" % e.entity_id)
		assert_not_null(e.get_component(Mover), "%s moves" % e.entity_id)
		assert_not_null(e.get_component(SkinnedSprite), "%s draws a sprite" % e.entity_id)
	assert_not_null(rubber.get_component(Emitter), "the rubber drone fires")
	assert_not_null(ink.get_component(Emitter), "the ink blot fires")
	assert_null(windup.get_component(Emitter), "a bulletless windup toy has no emitter")

	assert_eq(rubber.entity_id, &"rubber_drone")
	assert_eq(ink.entity_id, &"ink_blot")
	assert_eq(windup.entity_id, &"windup_toy")
	assert_almost_eq(rubber.health().max_hp, RUBBER.hp, 0.001)
	assert_almost_eq(ink.health().max_hp, INK.hp, 0.001)
	assert_almost_eq(windup.health().max_hp, WINDUP.hp, 0.001)

	assert_eq(INK_SHOT.id, &"ink_blot_shot")
	assert_eq(INK_SHOT.shape, PatternDef.Shape.FAN, "the ink spread is a fan")
	assert_eq(INK_SHOT.count, 3, "three bullets per spread")
	assert_true(INK_SHOT.aimed, "the spread aims at the player")
	var target := Vector2(200, 520)
	var fired := PatternRunner.fire(INK_SHOT, _field, BulletField.Team.ENEMY,
		ink.position, target)
	assert_eq(fired, 3, "the ink blot spits three bullets")
	assert_eq(_field.count(BulletField.Team.ENEMY), 3)
	var pool := _field.pools[BulletField.Team.ENEMY]
	var to_player := (target - ink.position).normalized()
	for i in INK_SHOT.count:
		assert_almost_eq(pool.vel[i].length(), INK_SHOT.speed, 0.001,
			"ink bullet %d keeps its speed" % i)
		assert_gt(pool.vel[i].normalized().dot(to_player), 0.9,
			"ink bullet %d heads broadly at the player" % i)


func test_rubber_drone_is_defined() -> void:
	assert_eq(RUBBER.id, &"rubber_drone")
	assert_eq(RUBBER.move.kind, MoveDef.Kind.SINE, "the rubber drone bounces on a sine")
	assert_gt(RUBBER.move.amplitude, 30.0, "the bounce has real travel")
	assert_gt(RUBBER.move.frequency, 1.0, "the bounce is brisk")
	assert_lt(RUBBER.move.velocity.x, 0.0, "it flies left")
	assert_almost_eq(RUBBER.fire_interval, 2.0, 0.001, "a volley about every 2 s")

	assert_eq(RUBBER_SHOT.id, &"rubber_drone_shot")
	assert_eq(RUBBER_SHOT.shape, PatternDef.Shape.FAN, "the aimed pair is a fan")
	assert_eq(RUBBER_SHOT.count, 2, "two bullets per volley")
	assert_true(RUBBER_SHOT.aimed, "the pair aims at the player")
	assert_not_null(RUBBER_SHOT.bullet, "the pair names its bullet")

	var e := _rubber()
	var emitter := e.get_component(Emitter) as Emitter
	assert_not_null(emitter, "the rubber drone has an Emitter")
	assert_almost_eq(emitter.interval, RUBBER.fire_interval, 0.001)
	assert_almost_eq(emitter.initial_delay, RUBBER.fire_delay, 0.001)
	_world.player_pos = Vector2(200, 560)

	var start_x := e.position.x
	var start_y := e.position.y
	var ys: Array[float] = []
	for i in int(ceil((RUBBER.fire_delay + 0.2) / DT)):
		e.tick(DT, _world)
		ys.append(e.position.y)
		if emitter.shots_fired > 0:
			break
	assert_eq(emitter.shots_fired, 1, "the rubber drone fires after its delay")
	assert_eq(_field.count(BulletField.Team.ENEMY), 2, "one volley is an aimed pair")
	assert_lt(e.position.x, start_x, "it has travelled left")

	var max_y := start_y
	var min_y := start_y
	for y in ys:
		max_y = maxf(max_y, y)
		min_y = minf(min_y, y)
	assert_gt(max_y - min_y, 5.0, "it visibly bounces on the way in")

	var pool := _field.pools[BulletField.Team.ENEMY]
	var to_player := (_world.player_pos - e.position).normalized()
	for i in RUBBER_SHOT.count:
		assert_almost_eq(pool.vel[i].length(), RUBBER_SHOT.speed, 0.001,
			"pair bullet %d keeps its speed" % i)
		assert_gt(pool.vel[i].normalized().dot(to_player), 0.9,
			"pair bullet %d heads broadly at the player" % i)


func test_windup_toy_is_defined() -> void:
	assert_eq(WINDUP.id, &"windup_toy")
	assert_eq(WINDUP.move.kind, MoveDef.Kind.DASH, "it marches in, then dashes")
	assert_lt(WINDUP.move.velocity.x, 0.0, "it walks straight left first")
	assert_gt(WINDUP.move.stop_x, 640.0, "it winds up on the right side")
	assert_gt(WINDUP.move.dash_speed, WINDUP.move.velocity.x * -1.0, "the dash is faster than the march")
	assert_true(WINDUP.patterns.is_empty(), "the windup toy never shoots")

	var e := _windup()
	assert_null(e.get_component(Emitter), "no emitter without patterns")
	_world.player_pos = Vector2(200, 620)
	var start := e.position

	for i in 120:
		e.tick(DT, _world)
		if e.position.x <= WINDUP.move.stop_x + 0.01:
			break
	assert_lt(e.position.x, start.x, "it marches toward the player")
	assert_almost_eq(e.position.x, WINDUP.move.stop_x, 0.01, "it walks in to stop_x")
	assert_eq(_field.count(BulletField.Team.ENEMY), 0, "it fires nothing while marching")

	var parked := e.position
	for i in int(ceil(WINDUP.move.dash_delay / DT)) - 2:
		e.tick(DT, _world)
	assert_almost_eq(e.position.x, parked.x, 0.01, "it winds up at stop_x")
	assert_almost_eq(e.position.y, parked.y, 0.01, "it holds its line while winding up")

	var lock := _world.player_pos
	for i in 60:
		e.tick(DT, _world)
	var dash_dir := (lock - parked).normalized()
	var moved := e.position - parked
	assert_gt(moved.length(), 100.0, "it dashes after the windup")
	assert_gt(moved.normalized().dot(dash_dir), 0.999, "the dash is a straight line at the player")
	assert_eq(_field.count(BulletField.Team.ENEMY), 0, "the dash fires nothing")

	var step_start := e.position
	e.tick(DT, _world)
	var step := (e.position - step_start).length()
	assert_almost_eq(step, WINDUP.move.dash_speed * DT, 0.01, "it keeps dashing at dash_speed")
	assert_eq(_field.count(BulletField.Team.ENEMY), 0, "still no bullets")
