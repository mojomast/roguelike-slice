extends GutTest
## ENM-L4D: three data-only level 4 enemies. The Pencil Dart dives fast at the
## player's lane and fires one aimed shot on the way in, the Sticker Swarm
## drifts left in a loose sine with no bullets, and the Eraser Block parks and
## fires a slow three-bullet fan every 3.2 s. None of them is wired into a stage.

const PENCIL: EnemyDef = preload("res://data/enemies/pencil_dart.tres")
const STICKER: EnemyDef = preload("res://data/enemies/sticker_swarm.tres")
const ERASER: EnemyDef = preload("res://data/enemies/eraser_block.tres")
const PENCIL_SHOT: PatternDef = preload("res://data/patterns/pencil_dart_shot.tres")
const STICKER_SHOT: PatternDef = preload("res://data/patterns/sticker_swarm_shot.tres")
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


func _pencil(at: Vector2 = Vector2(1000, 200)) -> Entity:
	var e := EnemyFactory.build(PENCIL, at)
	add_child_autofree(e)
	return e


func _sticker(at: Vector2 = Vector2(1000, 300)) -> Entity:
	var e := EnemyFactory.build(STICKER, at)
	add_child_autofree(e)
	return e


func _eraser(at: Vector2 = Vector2(1150, 320)) -> Entity:
	var e := EnemyFactory.build(ERASER, at)
	add_child_autofree(e)
	return e


func test_level4_d_enemies_load_and_build() -> void:
	assert_eq(PENCIL.id, &"pencil_dart")
	assert_eq(STICKER.id, &"sticker_swarm")
	assert_eq(ERASER.id, &"eraser_block")
	for def: EnemyDef in [PENCIL, STICKER, ERASER]:
		assert_false(def.display_name.is_empty(), "%s names itself" % def.id)
		assert_false(def.sprite_key.is_empty(), "%s names a sprite key" % def.id)
		assert_gt(def.points, 0, "%s scores" % def.id)
		assert_not_null(def.move, "%s moves" % def.id)

	assert_almost_eq(PENCIL.hp, 1.1 * DART.hp, 0.001, "about 1.1 darts' hp")
	assert_almost_eq(STICKER.hp, 1.0 * DART.hp, 0.001, "about 1 dart's hp")
	assert_almost_eq(ERASER.hp, 3.5 * DART.hp, 0.001, "about 3.5 darts' hp")

	assert_eq(PENCIL.patterns, [PENCIL_SHOT], "the pencil dart carries its aimed shot")
	assert_true(STICKER.patterns.is_empty(), "the sticker swarm carries no bullets")
	assert_null(STICKER.death_pattern, "the sticker swarm does not burst on death")
	assert_eq(ERASER.patterns, [STICKER_SHOT], "the eraser block carries the slow fan")

	var pencil := _pencil()
	var sticker := _sticker()
	var eraser := _eraser()
	for e: Entity in [pencil, sticker, eraser]:
		assert_eq(e.team, Entity.Team.ENEMY)
		assert_not_null(e.health(), "%s has health" % e.entity_id)
		assert_not_null(e.get_component(Hitbox), "%s has a hitbox" % e.entity_id)
		assert_not_null(e.get_component(Mover), "%s moves" % e.entity_id)
		assert_not_null(e.get_component(SkinnedSprite), "%s draws a sprite" % e.entity_id)
	assert_not_null(pencil.get_component(Emitter), "the pencil dart fires")
	assert_null(sticker.get_component(Emitter), "a bulletless sticker swarm has no emitter")
	assert_not_null(eraser.get_component(Emitter), "the eraser block fires")

	assert_eq(pencil.entity_id, &"pencil_dart")
	assert_eq(sticker.entity_id, &"sticker_swarm")
	assert_eq(eraser.entity_id, &"eraser_block")
	assert_almost_eq(pencil.health().max_hp, PENCIL.hp, 0.001)
	assert_almost_eq(sticker.health().max_hp, STICKER.hp, 0.001)
	assert_almost_eq(eraser.health().max_hp, ERASER.hp, 0.001)


func test_pencil_dart_is_defined() -> void:
	assert_eq(PENCIL.id, &"pencil_dart")
	assert_eq(PENCIL.move.kind, MoveDef.Kind.HOMING_Y,
		"it dives fast and levels out on the player's lane")
	assert_lt(PENCIL.move.velocity.x, -300.0, "the dive is fast")
	assert_gt(PENCIL.move.homing_rate, 3.0, "it levels out quickly")

	assert_eq(PENCIL_SHOT.id, &"pencil_dart_shot")
	assert_eq(PENCIL_SHOT.shape, PatternDef.Shape.SINGLE, "one aimed shot")
	assert_eq(PENCIL_SHOT.count, 1, "one bullet per shot")
	assert_true(PENCIL_SHOT.aimed, "the shot aims at the player")
	assert_not_null(PENCIL_SHOT.bullet, "the shot names its bullet")

	var e := _pencil(Vector2(1000, 200))
	var emitter := e.get_component(Emitter) as Emitter
	assert_not_null(emitter, "the pencil dart has an Emitter")
	assert_almost_eq(emitter.interval, PENCIL.fire_interval, 0.001)
	assert_almost_eq(emitter.initial_delay, PENCIL.fire_delay, 0.001)

	_world.player_pos = Vector2(200, 480)
	var origin := e.position
	var fire_origin := origin
	for i in int(ceil((PENCIL.fire_delay + 0.2) / DT)):
		e.tick(DT, _world)
		if emitter.shots_fired > 0:
			fire_origin = e.position
			break
	assert_eq(emitter.shots_fired, 1, "it fires once on the way in")
	assert_eq(_field.count(BulletField.Team.ENEMY), 1, "one shot is one bullet")
	assert_lt(fire_origin.x, origin.x - 100.0, "it has dived left before firing")
	assert_lt(fire_origin.y, _world.player_pos.y,
		"it fires while still diving toward the player's lane")

	var pool := _field.pools[BulletField.Team.ENEMY]
	var to_player := (_world.player_pos - fire_origin).normalized()
	assert_almost_eq(pool.vel[0].length(), PENCIL_SHOT.speed, 0.001,
		"the shot keeps its data speed")
	assert_gt(pool.vel[0].normalized().dot(to_player), 0.99,
		"the shot heads straight at the player")

	for i in int(ceil(2.0 / DT)):
		e.tick(DT, _world)
	assert_lt(e.position.x, origin.x - 700.0, "it keeps diving left at speed")
	assert_almost_eq(e.position.y, _world.player_pos.y, 0.01,
		"it levels out on the player's lane")
	assert_eq(emitter.shots_fired, 1, "it fires only once on the pass")


func test_eraser_block_is_defined() -> void:
	assert_eq(ERASER.id, &"eraser_block")
	assert_eq(ERASER.move.kind, MoveDef.Kind.STOP_AND_GO, "it parks before firing")
	assert_lt(ERASER.move.velocity.x, 0.0, "it flies in from the right")
	assert_gt(ERASER.move.hold_time, 4.8, "it holds long enough for more than one volley")
	assert_almost_eq(ERASER.fire_interval, 3.2, 0.001, "a volley about every 3.2 s")

	assert_eq(STICKER_SHOT.id, &"sticker_swarm_shot")
	assert_eq(STICKER_SHOT.shape, PatternDef.Shape.FAN, "the volley is a three-way fan")
	assert_eq(STICKER_SHOT.count, 3, "three bullets per volley")
	assert_true(STICKER_SHOT.aimed, "the fan aims at the player")
	assert_lt(STICKER_SHOT.speed, 180.0, "the fan is slow")
	assert_not_null(STICKER_SHOT.bullet, "the fan names its bullet")

	var e := _eraser()
	var emitter := e.get_component(Emitter) as Emitter
	assert_not_null(emitter, "the eraser block has an Emitter")
	assert_almost_eq(emitter.interval, ERASER.fire_interval, 0.001)
	assert_almost_eq(emitter.initial_delay, ERASER.fire_delay, 0.001)

	for i in 180:
		e.tick(DT, _world)
		if e.position.x <= ERASER.move.stop_x + 0.01:
			break
	assert_almost_eq(e.position.x, ERASER.move.stop_x, 0.01, "it parks at stop_x")

	_world.player_pos = Vector2(200, 520)
	var fire_origin := e.position
	for i in int(ceil((ERASER.fire_delay + 0.2) / DT)):
		e.tick(DT, _world)
		if emitter.shots_fired > 0:
			fire_origin = e.position
			break
	assert_eq(emitter.shots_fired, 1, "it fires after parking")
	assert_almost_eq(e.position.x, ERASER.move.stop_x, 0.01, "it is still parked when it fires")
	assert_eq(_field.count(BulletField.Team.ENEMY), 3, "one volley is a three-way fan")

	var pool := _field.pools[BulletField.Team.ENEMY]
	var to_player := (_world.player_pos - fire_origin).normalized()
	for i in STICKER_SHOT.count:
		assert_almost_eq(pool.vel[i].length(), STICKER_SHOT.speed, 0.001,
			"fan bullet %d keeps its slow speed" % i)
		assert_gt(pool.vel[i].normalized().dot(to_player), 0.9,
			"fan bullet %d heads broadly at the player" % i)

	for i in 194:
		e.tick(DT, _world)
	assert_eq(emitter.shots_fired, 2, "the next volley comes about 3.2 s later")
	assert_almost_eq(e.position.x, ERASER.move.stop_x, 0.01, "it stays parked")
	assert_eq(_field.count(BulletField.Team.ENEMY), 6, "two volleys are six bullets")
