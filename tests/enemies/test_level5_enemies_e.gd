extends GutTest
## ENM-L5E: three data-only level 5 enemies. A Marrow Pump parks and pulses a
## five-bullet ring, a Slag Spitter crawls and spits a slow arcing three-way,
## and a Synapse Node drifts in a small circle while firing a fast single shot.
## None of them is wired into a stage here.
##
## The art bee still owns enemy_marrow_pump, enemy_slag_spitter and
## enemy_synapse_node, so these defs borrow the closest shipped sprite keys
## until that art lands.

const PUMP: EnemyDef = preload("res://data/enemies/marrow_pump.tres")
const SPITTER: EnemyDef = preload("res://data/enemies/slag_spitter.tres")
const SYNAPSE: EnemyDef = preload("res://data/enemies/synapse_node.tres")
const DART: EnemyDef = preload("res://data/enemies/dart.tres")
const PUMP_SHOT: PatternDef = preload("res://data/patterns/marrow_pump_shot.tres")
const SPITTER_SHOT: PatternDef = preload("res://data/patterns/slag_spitter_shot.tres")
const SNIPER_SHOT: PatternDef = preload("res://data/patterns/sniper_shot.tres")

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


func _build(def: EnemyDef, at: Vector2 = Vector2(1000, 300)) -> Entity:
	var e := EnemyFactory.build(def, at)
	add_child_autofree(e)
	return e


func _angle(pool: BulletPool, slot: int) -> float:
	return fposmod(rad_to_deg(pool.vel[slot].angle()), 360.0)


func test_level5_e_enemies_load_and_build() -> void:
	assert_eq(PUMP.id, &"marrow_pump")
	assert_eq(SPITTER.id, &"slag_spitter")
	assert_eq(SYNAPSE.id, &"synapse_node")
	assert_eq(PUMP.display_name, "Marrow Pump")
	assert_eq(SPITTER.display_name, "Slag Spitter")
	assert_eq(SYNAPSE.display_name, "Synapse Node")
	for def: EnemyDef in [PUMP, SPITTER, SYNAPSE]:
		assert_false(def.sprite_key.is_empty(), "%s names a sprite key" % def.id)
		assert_gt(def.points, 0, "%s scores" % def.id)
	assert_ne(PUMP.id, &"dart", "the pump does not reuse an existing id")
	assert_ne(SPITTER.id, &"leech", "the spitter does not reuse an existing id")
	assert_ne(SYNAPSE.id, &"pulsar", "the node does not reuse an existing id")

	assert_almost_eq(PUMP.hp, 3.5 * DART.hp, 0.001, "about 3.5 darts' hp")
	assert_almost_eq(SPITTER.hp, 2.0 * DART.hp, 0.001, "about 2 darts' hp")
	assert_almost_eq(SYNAPSE.hp, 1.5 * DART.hp, 0.001, "about 1.5 darts' hp")
	assert_eq(PUMP.sprite_key, "enemy_marrow_turret", "borrows marrow art for now")
	assert_eq(SPITTER.sprite_key, "enemy_vein_crawler", "borrows crawler art for now")
	assert_eq(SYNAPSE.sprite_key, "enemy_orbiter", "borrows floating-drone art for now")

	assert_eq(PUMP.patterns, [PUMP_SHOT], "the pump carries its ring")
	assert_eq(SPITTER.patterns, [SPITTER_SHOT], "the spitter carries its three-way")
	assert_eq(SYNAPSE.patterns, [SNIPER_SHOT], "the node reuses the fast aimed shot")
	assert_eq(PUMP.move.kind, MoveDef.Kind.STOP_AND_GO, "the pump parks")
	assert_eq(SPITTER.move.kind, MoveDef.Kind.SINE, "the spitter crawls in a slow wave")
	assert_eq(SYNAPSE.move.kind, MoveDef.Kind.HOVER, "the node hovers")

	assert_eq(PUMP_SHOT.id, &"marrow_pump_shot")
	assert_eq(PUMP_SHOT.shape, PatternDef.Shape.RING, "the pulse is a full ring")
	assert_eq(PUMP_SHOT.count, 5, "five bullets cover the ring")
	assert_lt(PUMP_SHOT.speed, 200.0, "the pulse ring is slow")
	assert_not_null(PUMP_SHOT.bullet, "the pulse names its bullet")

	assert_eq(SPITTER_SHOT.id, &"slag_spitter_shot")
	assert_eq(SPITTER_SHOT.shape, PatternDef.Shape.FAN, "the spit is a three-way fan")
	assert_eq(SPITTER_SHOT.count, 3, "three bullets per spit")
	assert_true(SPITTER_SHOT.aimed, "the spit aims at the player")
	assert_lt(SPITTER_SHOT.speed, 200.0, "the spit is slow")
	assert_not_null(SPITTER_SHOT.bullet, "the spit names its bullet")
	assert_gt(SPITTER_SHOT.bullet.turn_rate, 0.0, "its bullets arc as they fly")

	for def: EnemyDef in [PUMP, SPITTER, SYNAPSE]:
		var e := _build(def)
		assert_eq(e.def, def)
		assert_eq(e.entity_id, def.id)
		assert_eq(e.team, Entity.Team.ENEMY)
		assert_eq(e.points, def.points)
		var health := e.get_component(Health) as Health
		assert_not_null(health, "%s has health" % def.id)
		assert_almost_eq(health.max_hp, def.hp, 0.001, "%s uses its data hp" % def.id)
		var hitbox := e.get_component(Hitbox) as Hitbox
		assert_not_null(hitbox, "%s has a hitbox" % def.id)
		assert_almost_eq(hitbox.radius, def.hitbox_radius, 0.001)
		assert_not_null(e.get_component(Mover), "%s moves" % def.id)
		assert_not_null(e.get_component(Emitter), "%s fires" % def.id)
		assert_not_null(e.get_component(SkinnedSprite), "%s draws a sprite" % def.id)


func test_marrow_pump_is_defined() -> void:
	assert_eq(PUMP.id, &"marrow_pump")
	assert_eq(PUMP.display_name, "Marrow Pump")
	assert_eq(PUMP.move.kind, MoveDef.Kind.STOP_AND_GO, "it flies in and parks")
	assert_lt(PUMP.move.velocity.x, 0.0, "it comes from the right")
	assert_gt(PUMP.move.hold_time, 0.0, "it holds before leaving")
	assert_gt(PUMP.move.stop_x, 640.0, "it parks on the right side")
	assert_almost_eq(PUMP.fire_interval, 3.0, 0.001, "it pulses about every 3 s")
	assert_gt(PUMP.size.x, DART.size.x, "a bigger body than a dart")
	assert_gt(PUMP.hitbox_radius, DART.hitbox_radius, "a wider hitbox than a dart")

	var pump := _build(PUMP, Vector2(1000, 300))
	var emitter := pump.get_component(Emitter) as Emitter
	assert_not_null(emitter, "the pump carries an Emitter")
	assert_almost_eq(emitter.interval, PUMP.fire_interval, 0.001)
	assert_eq(emitter.patterns, PUMP.patterns)

	for i in int(ceil((PUMP.fire_delay + 0.5) / DT)):
		pump.tick(DT, _world)
		if emitter.shots_fired > 0:
			break
	assert_eq(emitter.shots_fired, 1, "the pump pulses once after its delay")
	assert_almost_eq(pump.position.x, PUMP.move.stop_x, 1.0,
		"it is parked at its hold point when it pulses")
	assert_eq(_field.count(BulletField.Team.ENEMY), PUMP_SHOT.count,
		"one pulse is a five-bullet ring")

	var pool := _field.pools[BulletField.Team.ENEMY]
	var base := _angle(pool, 0)
	for i in PUMP_SHOT.count:
		assert_almost_eq(pool.vel[i].length(), PUMP_SHOT.speed, 1.0,
			"ring bullet %d keeps its speed" % i)
		assert_almost_eq(fposmod(_angle(pool, i) - base, 360.0),
			360.0 * i / PUMP_SHOT.count, 0.5,
			"ring bullet %d keeps its even spacing" % i)

	for i in int(ceil((PUMP.fire_interval + 0.2) / DT)):
		pump.tick(DT, _world)
	assert_gte(emitter.shots_fired, 2, "the pump keeps pulsing on its interval")


func test_synapse_node_is_defined() -> void:
	assert_eq(SYNAPSE.id, &"synapse_node")
	assert_eq(SYNAPSE.display_name, "Synapse Node")
	assert_eq(SYNAPSE.move.kind, MoveDef.Kind.HOVER, "it holds and drifts")
	assert_lt(SYNAPSE.move.velocity.x, 0.0, "it comes from the right")
	assert_gt(SYNAPSE.move.stop_x, 640.0, "it settles on the right side")
	assert_gt(SYNAPSE.move.amplitude, 0.0, "it wanders")
	assert_lt(SYNAPSE.move.amplitude, 30.0, "the drift is small")
	assert_gt(SYNAPSE.move.frequency, 0.0, "the drift has a readable rhythm")
	assert_almost_eq(SYNAPSE.fire_interval, 1.9, 0.001, "it fires about every 1.9 s")
	assert_lt(SYNAPSE.hp, SPITTER.hp, "it is frailer than the spitter")
	assert_gt(SYNAPSE.hp, DART.hp, "it is tougher than a dart")

	var node := _build(SYNAPSE, Vector2(SYNAPSE.move.stop_x, 300))
	var emitter := node.get_component(Emitter) as Emitter
	assert_not_null(emitter, "the node carries an Emitter")
	assert_almost_eq(emitter.interval, SYNAPSE.fire_interval, 0.001)

	for i in int(ceil((SYNAPSE.fire_delay + 0.5) / DT)):
		node.tick(DT, _world)
		if emitter.shots_fired > 0:
			break
	assert_eq(emitter.shots_fired, 1, "the node fires after its delay")
	assert_eq(_field.count(BulletField.Team.ENEMY), SNIPER_SHOT.count,
		"one shot is a single bullet")

	var pool := _field.pools[BulletField.Team.ENEMY]
	var to_player := (_world.player_pos - node.position).normalized()
	assert_almost_eq(pool.vel[0].length(), SNIPER_SHOT.speed, 1.0,
		"the shot keeps its fast speed")
	assert_gt(pool.vel[0].normalized().dot(to_player), 0.98,
		"the shot heads at the player")

	var min_x := node.position.x
	var max_x := node.position.x
	var min_y := node.position.y
	var max_y := node.position.y
	for i in 240:
		node.tick(DT, _world)
		min_x = minf(min_x, node.position.x)
		max_x = maxf(max_x, node.position.x)
		min_y = minf(min_y, node.position.y)
		max_y = maxf(max_y, node.position.y)

	assert_gt(max_x - min_x, 0.0, "it drifts sideways")
	assert_gt(max_y - min_y, 0.0, "it drifts vertically")
	assert_lt(max_x - min_x, SYNAPSE.move.amplitude, "the sideways drift stays in a small circle")
	assert_lt(max_y - min_y, 2.0 * SYNAPSE.move.amplitude + 1.0,
		"the vertical drift stays in a small circle")
	assert_almost_eq((min_x + max_x) * 0.5, SYNAPSE.move.stop_x, 1.0,
		"it circles its stop point")
	assert_almost_eq((min_y + max_y) * 0.5, 300.0, 1.0,
		"it circles its arrival lane")
