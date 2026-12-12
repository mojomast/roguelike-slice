extends GutTest
## ENM-27: two more data-only blood-level enemies. A Mast Cell is a round,
## granule-packed cell that holds station and fires an eight-bullet ring every
## three seconds. A Dendritic Cell is a spiny star that steers weakly toward
## the player's lane and carries no bullets. Neither is wired into a stage.

const MAST: EnemyDef = preload("res://data/enemies/mast_cell.tres")
const DENDRITIC: EnemyDef = preload("res://data/enemies/dendritic_cell.tres")
const MAST_BURST: PatternDef = preload("res://data/patterns/mast_cell_burst.tres")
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


func _mast(at: Vector2 = Vector2(1300, 360)) -> Entity:
	var e := EnemyFactory.build(MAST, at)
	add_child_autofree(e)
	return e


func _dendritic(at: Vector2 = Vector2(1100, 200)) -> Entity:
	var e := EnemyFactory.build(DENDRITIC, at)
	add_child_autofree(e)
	return e


func _angle(pool: BulletPool, slot: int) -> float:
	return fposmod(rad_to_deg(pool.vel[slot].angle()), 360.0)


func test_b44b_blood_enemies_load_and_build() -> void:
	assert_eq(MAST.id, &"mast_cell")
	assert_eq(DENDRITIC.id, &"dendritic_cell")
	assert_eq(MAST.display_name, "Mast Cell")
	assert_eq(DENDRITIC.display_name, "Dendritic Cell")
	for def: EnemyDef in [MAST, DENDRITIC]:
		assert_false(def.sprite_key.is_empty(), "%s names a sprite key" % def.id)
		assert_gt(def.size.x, 0.0, "%s has a width" % def.id)
		assert_gt(def.size.y, 0.0, "%s has a height" % def.id)
		assert_gt(def.hp, 0.0, "%s has hp" % def.id)
		assert_gt(def.hitbox_radius, 0.0, "%s has a hitbox" % def.id)
		assert_gt(def.points, 0, "%s scores" % def.id)
		assert_null(def.scene, "%s is composed from data" % def.id)
		assert_null(def.death_pattern, "%s has no death volley" % def.id)

	assert_almost_eq(MAST.hp, 2.0 * DART.hp, 0.001, "the mast cell has about 2 darts' hp")
	assert_almost_eq(DENDRITIC.hp, 1.4 * DART.hp, 0.001,
		"the dendritic cell has about 1.4 darts' hp")

	assert_eq(MAST.patterns, [MAST_BURST], "the mast cell carries the ring burst")
	assert_eq(MAST.move.kind, MoveDef.Kind.HOVER, "the mast cell holds station")
	assert_lt(absf(MAST.move.velocity.x), 200.0, "it creeps into its station")
	assert_gt(MAST.move.stop_x, 1000.0, "it stops in the right half of the field")
	assert_true(MAST.patterns[0] != null, "its ring lives in data")

	assert_true(DENDRITIC.patterns.is_empty(), "the dendritic cell carries no bullets")
	assert_eq(DENDRITIC.move.kind, MoveDef.Kind.HOMING_Y, "it steers toward the player")
	assert_gt(DENDRITIC.move.homing_rate, 0.0, "the homing is real")
	assert_lt(DENDRITIC.move.homing_rate, 1.0, "the homing is weak")
	assert_lt(DENDRITIC.move.velocity.x, 0.0, "it still drifts toward the player")

	var mast := _mast()
	var dendritic := _dendritic()
	for e: Entity in [mast, dendritic]:
		assert_eq(e.team, Entity.Team.ENEMY)
		assert_not_null(e.health(), "%s has health" % e.entity_id)
		assert_not_null(e.get_component(Hitbox), "%s has a hitbox" % e.entity_id)
		assert_not_null(e.get_component(Mover), "%s moves" % e.entity_id)
		assert_not_null(e.get_component(SkinnedSprite), "%s draws a sprite" % e.entity_id)
	assert_not_null(mast.get_component(Emitter), "the mast cell fires its ring")
	assert_null(dendritic.get_component(Emitter), "a bulletless cell has no emitter")

	assert_eq(mast.entity_id, &"mast_cell")
	assert_eq(dendritic.entity_id, &"dendritic_cell")
	assert_almost_eq(mast.health().max_hp, MAST.hp, 0.001)
	assert_almost_eq(dendritic.health().max_hp, DENDRITIC.hp, 0.001)
	var mast_hitbox := mast.get_component(Hitbox) as Hitbox
	var dendritic_hitbox := dendritic.get_component(Hitbox) as Hitbox
	assert_almost_eq(mast_hitbox.radius, MAST.hitbox_radius, 0.001)
	assert_almost_eq(dendritic_hitbox.radius, DENDRITIC.hitbox_radius, 0.001)


func test_mast_cell_fires_a_ring_burst() -> void:
	assert_eq(MAST_BURST.id, &"mast_cell_burst")
	assert_eq(MAST_BURST.shape, PatternDef.Shape.RING, "the burst is a full ring")
	assert_eq(MAST_BURST.count, 8, "eight bullets cover the ring")
	assert_lt(MAST_BURST.speed, 140.0, "the ring is slow")
	assert_not_null(MAST_BURST.bullet, "the burst names its bullet")
	assert_almost_eq(MAST.fire_interval, 3.0, 0.001, "it bursts every three seconds")

	var mast := _mast()
	var emitter := mast.get_component(Emitter) as Emitter
	assert_not_null(emitter, "the mast cell has an Emitter")
	assert_almost_eq(emitter.interval, MAST.fire_interval, 0.001)
	assert_almost_eq(emitter.initial_delay, MAST.fire_delay, 0.001)

	for i in int(ceil((MAST.fire_delay + 1.0) / DT)):
		mast.tick(DT, _world)
		if emitter.shots_fired > 0:
			break
	assert_eq(emitter.shots_fired, 1, "the mast cell bursts once after its delay")
	assert_almost_eq(mast.position.x, MAST.move.stop_x, 3.0,
		"it is parked at its station when it bursts")
	assert_eq(_field.count(BulletField.Team.ENEMY), MAST_BURST.count,
		"the burst is an eight-bullet ring")

	var pool := _field.pools[BulletField.Team.ENEMY]
	var base := _angle(pool, 0)
	for i in MAST_BURST.count:
		assert_almost_eq(pool.vel[i].length(), MAST_BURST.speed, 1.0,
			"ring bullet %d keeps its speed" % i)
		assert_almost_eq(fposmod(_angle(pool, i) - base, 360.0),
			360.0 * i / MAST_BURST.count, 0.5,
			"ring bullet %d keeps its even spacing" % i)

	var spawned_before := _field.count(BulletField.Team.ENEMY)
	for i in int(ceil((MAST.fire_interval + 0.5) / DT)):
		mast.tick(DT, _world)
		if emitter.shots_fired > 1:
			break
	assert_eq(emitter.shots_fired, 2, "the mast cell bursts again on its interval")
	assert_eq(_field.count(BulletField.Team.ENEMY) - spawned_before, MAST_BURST.count,
		"the second burst is another eight bullets")
	assert_lt(absf(mast.position.x - MAST.move.stop_x), 3.0,
		"the mast cell stays at its station between bursts")
	assert_lt(absf(mast.position.y - 360.0), MAST.move.amplitude + 0.5,
		"its hold only wobbles a little")


func test_dendritic_cell_homes_weakly() -> void:
	assert_true(DENDRITIC.patterns.is_empty(), "the dendritic cell never fires")
	assert_eq(DENDRITIC.move.kind, MoveDef.Kind.HOMING_Y, "it homes on the player's lane")
	assert_gt(DENDRITIC.move.homing_rate, 0.0, "it does steer")
	assert_lt(DENDRITIC.move.homing_rate, 1.0, "the steering is weak")

	var dendritic := _dendritic(Vector2(1100, 200))
	_world.player_pos = Vector2(200, 520)
	var start := dendritic.position
	var start_gap := absf(start.y - _world.player_pos.y)

	for i in 60:
		dendritic.tick(DT, _world)

	assert_lt(dendritic.position.x, start.x, "it drifts left in the meantime")
	assert_almost_eq(dendritic.position.x, start.x + DENDRITIC.move.velocity.x * 60.0 * DT, 0.5,
		"it keeps its data speed")
	assert_gt(dendritic.position.y, start.y, "it steers down toward a player below")
	assert_lt(absf(dendritic.position.y - _world.player_pos.y), start_gap,
		"the weak homing closes the gap")
	assert_lt(dendritic.position.y, _world.player_pos.y,
		"one second of weak homing does not snap onto the player")
	assert_almost_eq(dendritic.position.y - start.y, DENDRITIC.move.homing_rate * 60.0,
		1.0, "it closes the lane at the data homing rate")

	var below := dendritic.position.y
	_world.player_pos = Vector2(200, 80)
	for i in 60:
		dendritic.tick(DT, _world)
	assert_lt(dendritic.position.y, below, "it reverses when the player moves above")
	assert_gt(dendritic.position.y, _world.player_pos.y,
		"it still only creeps toward the new lane")
	assert_eq(_field.count(BulletField.Team.ENEMY), 0, "a dendritic cell never fires")
