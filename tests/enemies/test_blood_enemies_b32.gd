extends GutTest
## ENM-21: two data-only blood-level enemies. The Antibody is a Y-shaped
## hunter that slowly homes on the player's height and fires one aimed dart
## every 2.2 s. The Tapeworm Head is a tough sine weaver with no bullets that
## always leaves a medal. Neither is wired into a stage.

const ANTIBODY: EnemyDef = preload("res://data/enemies/antibody.tres")
const TAPEWORM_HEAD: EnemyDef = preload("res://data/enemies/tapeworm_head.tres")
const ANTIBODY_DART: PatternDef = preload("res://data/patterns/antibody_dart.tres")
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


func _antibody(at: Vector2 = Vector2(1100, 360)) -> Entity:
	var e := EnemyFactory.build(ANTIBODY, at)
	add_child_autofree(e)
	return e


func _tapeworm_head(at: Vector2 = Vector2(1100, 360)) -> Entity:
	var e := EnemyFactory.build(TAPEWORM_HEAD, at)
	add_child_autofree(e)
	return e


func test_b32_blood_enemies_load_and_build() -> void:
	assert_eq(ANTIBODY.id, &"antibody")
	assert_eq(TAPEWORM_HEAD.id, &"tapeworm_head")
	assert_eq(ANTIBODY.display_name, "Antibody")
	assert_eq(TAPEWORM_HEAD.display_name, "Tapeworm Head")
	for def: EnemyDef in [ANTIBODY, TAPEWORM_HEAD]:
		assert_false(def.sprite_key.is_empty(), "%s names a sprite key" % def.id)
		assert_gt(def.size.x, 0.0, "%s has a width" % def.id)
		assert_gt(def.size.y, 0.0, "%s has a height" % def.id)
		assert_gt(def.hp, 0.0, "%s has hp" % def.id)
		assert_gt(def.hitbox_radius, 0.0, "%s has a hitbox" % def.id)
		assert_gt(def.points, 0, "%s scores" % def.id)

	assert_almost_eq(ANTIBODY.hp, 2.0 * DART.hp, 0.001, "the antibody has about 2 darts' hp")
	assert_almost_eq(TAPEWORM_HEAD.hp, 5.0 * DART.hp, 0.001, "the head has about 5 darts' hp")

	assert_eq(ANTIBODY.patterns, [ANTIBODY_DART], "the antibody carries one aimed dart")
	assert_eq(ANTIBODY.move.kind, MoveDef.Kind.HOMING_Y, "the antibody homes on the player")
	assert_eq(TAPEWORM_HEAD.patterns, [], "the tapeworm head carries no bullets")
	assert_eq(TAPEWORM_HEAD.move.kind, MoveDef.Kind.SINE, "the tapeworm head weaves")
	assert_not_null(TAPEWORM_HEAD.drop, "the tapeworm head drops a reward")
	assert_gt(TAPEWORM_HEAD.drop.medal_chance, 0.0, "the tough head rewards a medal")

	var antibody := _antibody()
	var head := _tapeworm_head()
	for e: Entity in [antibody, head]:
		assert_eq(e.team, Entity.Team.ENEMY)
		assert_not_null(e.health(), "%s has health" % e.entity_id)
		assert_not_null(e.get_component(Hitbox), "%s has a hitbox" % e.entity_id)
		assert_not_null(e.get_component(Mover), "%s moves" % e.entity_id)
		assert_not_null(e.get_component(SkinnedSprite), "%s draws a sprite" % e.entity_id)
	assert_not_null(antibody.get_component(Emitter), "the antibody fires its dart")
	assert_null(head.get_component(Emitter), "a bulletless head has no emitter")

	assert_eq(antibody.entity_id, &"antibody")
	assert_eq(head.entity_id, &"tapeworm_head")
	assert_eq(antibody.def, ANTIBODY)
	assert_eq(head.def, TAPEWORM_HEAD)
	assert_almost_eq(antibody.health().max_hp, ANTIBODY.hp, 0.001)
	assert_almost_eq(head.health().max_hp, TAPEWORM_HEAD.hp, 0.001)


func test_antibody_homes_and_fires_darts() -> void:
	assert_eq(ANTIBODY_DART.id, &"antibody_dart")
	assert_not_null(ANTIBODY_DART.bullet, "the dart names its bullet")
	assert_eq(ANTIBODY_DART.shape, PatternDef.Shape.SINGLE, "one dart per volley")
	assert_eq(ANTIBODY_DART.count, 1, "one bullet per dart")
	assert_true(ANTIBODY_DART.aimed, "the dart aims at the player")
	assert_eq(ANTIBODY_DART.bursts, 1, "a single dart, not a burst")
	assert_gt(ANTIBODY_DART.speed, 200.0, "the dart travels faster than a drift")
	assert_lt(ANTIBODY.move.homing_rate, 1.5, "it homes slowly")

	var below := _antibody(Vector2(1100, 200))
	_world.player_pos = Vector2(200, 620)
	var below_start := below.position
	for i in 30:
		below.tick(DT, _world)
	assert_lt(below.position.x, below_start.x, "the antibody drifts left")
	assert_gt(below.position.y, below_start.y, "it steers down towards a player below")
	assert_lt(below.position.y, _world.player_pos.y, "it homes gradually, not instantly")

	var above := _antibody(Vector2(1100, 620))
	_world.player_pos = Vector2(200, 100)
	var above_start := above.position
	for i in 30:
		above.tick(DT, _world)
	assert_lt(above.position.y, above_start.y, "it steers up towards a player above")
	assert_gt(above.position.y, _world.player_pos.y, "it homes gradually, not instantly")

	var e := _antibody(Vector2(1100, 360))
	_world.player_pos = Vector2(200, 420)
	var emitter := e.get_component(Emitter) as Emitter
	assert_not_null(emitter, "the antibody has an Emitter")
	assert_almost_eq(emitter.interval, 2.2, 0.001, "it fires about every 2.2 s")
	assert_almost_eq(emitter.initial_delay, ANTIBODY.fire_delay, 0.001)
	assert_almost_eq(emitter.telegraph, ANTIBODY.telegraph, 0.001)

	# GDScript lambdas capture locals by value, so the clock lives in an Array.
	var clock := [0.0]
	var marks := []
	emitter.fired.connect(func(_p: PatternDef) -> void: marks.append(clock[0]))
	var max_ticks := int(ceil((ANTIBODY.fire_delay + ANTIBODY.fire_interval * 2.0 + 0.5) / DT))
	for i in max_ticks:
		e.tick(DT, _world)
		clock[0] += DT
		if emitter.shots_fired >= 2:
			break

	assert_eq(marks.size(), 2, "the antibody fires one dart per interval")
	assert_eq(_field.count(BulletField.Team.ENEMY), 2)
	for i in range(1, marks.size()):
		assert_almost_eq(float(marks[i]) - float(marks[i - 1]), ANTIBODY.fire_interval, 0.05,
			"darts are spaced about one interval apart")

	var pool := _field.pools[BulletField.Team.ENEMY]
	for i in _field.count(BulletField.Team.ENEMY):
		var velocity: Vector2 = pool.vel[i]
		assert_almost_eq(velocity.length(), ANTIBODY_DART.speed, 1.0,
			"dart %d keeps its speed" % i)
		var to_player := (_world.player_pos - pool.pos[i]).normalized()
		assert_gt(velocity.normalized().dot(to_player), 0.999,
			"dart %d heads at the player" % i)


func test_tapeworm_head_is_tough_and_weaves() -> void:
	assert_gt(TAPEWORM_HEAD.move.amplitude, 40.0, "the weave is wide")
	assert_gt(TAPEWORM_HEAD.move.frequency, 0.0, "the weave has a period")
	assert_lt(TAPEWORM_HEAD.move.frequency, 1.0, "the weave is slow and readable")
	assert_lt(TAPEWORM_HEAD.move.velocity.x, 0.0, "it travels left with the stage")
	assert_eq(TAPEWORM_HEAD.drop.medal_chance, 1.0, "a tough head always pays a medal")

	var head := _tapeworm_head(Vector2(1100, 360))
	var start := head.position
	var min_y := start.y
	var max_y := start.y
	assert_eq(_field.count(BulletField.Team.ENEMY), 0)

	for i in 120:
		head.tick(DT, _world)
		min_y = minf(min_y, head.position.y)
		max_y = maxf(max_y, head.position.y)

	assert_lt(head.position.x, start.x, "the head travels left")
	assert_almost_eq(head.position.x, start.x + TAPEWORM_HEAD.move.velocity.x * 120.0 * DT, 1.0,
		"it keeps its data speed")
	assert_gt(max_y - min_y, TAPEWORM_HEAD.move.amplitude, "the head sweeps a wide weave")
	assert_almost_eq(head.position.y, start.y, 1.0,
		"one whole weave cycle returns it to its lane")
	assert_eq(_field.count(BulletField.Team.ENEMY), 0, "a tapeworm head never fires")
