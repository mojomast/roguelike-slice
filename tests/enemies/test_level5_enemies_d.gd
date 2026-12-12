extends GutTest
## ENM-L5D: three data-only level 5 enemies. A Steam Vent rides the floor and
## puffs a short vertical burst, a Cable Snake slithers in a wide sine and
## fires a fast aimed shot, and a Hive Cell drifts in and bursts into a ring
## when it dies. None of them is wired into a stage.

const STEAM: EnemyDef = preload("res://data/enemies/steam_vent.tres")
const CABLE: EnemyDef = preload("res://data/enemies/cable_snake.tres")
const HIVE: EnemyDef = preload("res://data/enemies/hive_cell.tres")
const DART: EnemyDef = preload("res://data/enemies/dart.tres")
const STEAM_SHOT: PatternDef = preload("res://data/patterns/steam_vent_shot.tres")
const CABLE_SHOT: PatternDef = preload("res://data/patterns/cable_snake_shot.tres")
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


func _steam(at: Vector2 = Vector2(1000, 620)) -> Entity:
	var e := EnemyFactory.build(STEAM, at)
	add_child_autofree(e)
	return e


func _cable(at: Vector2 = Vector2(1000, 300)) -> Entity:
	var e := EnemyFactory.build(CABLE, at)
	add_child_autofree(e)
	return e


func _hive(at: Vector2 = Vector2(900, 360)) -> Entity:
	var e := EnemyFactory.build(HIVE, at)
	add_child_autofree(e)
	return e


func test_level5_d_enemies_load_and_build() -> void:
	assert_eq(STEAM.id, &"steam_vent")
	assert_eq(CABLE.id, &"cable_snake")
	assert_eq(HIVE.id, &"hive_cell")
	for def: EnemyDef in [STEAM, CABLE, HIVE]:
		assert_false(def.display_name.is_empty(), "%s names itself" % def.id)
		assert_false(def.sprite_key.is_empty(), "%s names a sprite key" % def.id)
		assert_gt(def.points, 0, "%s scores" % def.id)
		assert_not_null(def.move, "%s moves" % def.id)

	assert_almost_eq(STEAM.hp, 2.0 * DART.hp, 0.001, "the steam vent has about 2 darts' hp")
	assert_almost_eq(CABLE.hp, 2.0 * DART.hp, 0.001, "the cable snake has about 2 darts' hp")
	assert_almost_eq(HIVE.hp, 1.8 * DART.hp, 0.001, "the hive cell has about 1.8 darts' hp")

	assert_eq(STEAM.patterns, [STEAM_SHOT], "the steam vent carries its puff")
	assert_eq(CABLE.patterns, [CABLE_SHOT], "the cable snake carries its shot")
	assert_true(HIVE.patterns.is_empty(), "the hive cell carries no live volley")
	assert_not_null(HIVE.death_pattern, "the hive cell bursts on death")

	assert_eq(STEAM.move.kind, MoveDef.Kind.SCROLL, "the steam vent rides the floor")
	assert_eq(CABLE.move.kind, MoveDef.Kind.SINE, "the cable snake slithers")
	assert_gt(CABLE.move.amplitude, 70.0, "the snake's sine is wide")
	assert_eq(HIVE.move.kind, MoveDef.Kind.LINEAR, "the hive cell drifts in")
	assert_lt(HIVE.move.velocity.x, 0.0, "the hive cell drifts left")

	var steam := _steam()
	var cable := _cable()
	var hive := _hive()
	for e: Entity in [steam, cable, hive]:
		assert_eq(e.team, Entity.Team.ENEMY)
		assert_not_null(e.health(), "%s has health" % e.entity_id)
		assert_not_null(e.get_component(Hitbox), "%s has a hitbox" % e.entity_id)
		assert_not_null(e.get_component(Mover), "%s moves" % e.entity_id)
		assert_not_null(e.get_component(SkinnedSprite), "%s draws a sprite" % e.entity_id)
	assert_not_null(steam.get_component(Emitter), "the steam vent fires")
	assert_not_null(cable.get_component(Emitter), "the cable snake fires")
	assert_null(hive.get_component(Emitter), "a bulletless hive cell has no emitter")
	assert_not_null(hive.get_component(DeathBurst), "the hive cell carries its death ring")

	assert_eq(steam.entity_id, &"steam_vent")
	assert_eq(cable.entity_id, &"cable_snake")
	assert_eq(hive.entity_id, &"hive_cell")
	assert_almost_eq(steam.health().max_hp, STEAM.hp, 0.001)
	assert_almost_eq(cable.health().max_hp, CABLE.hp, 0.001)
	assert_almost_eq(hive.health().max_hp, HIVE.hp, 0.001)

	var emitter := cable.get_component(Emitter) as Emitter
	assert_almost_eq(emitter.interval, CABLE.fire_interval, 0.001)
	assert_almost_eq(emitter.initial_delay, CABLE.fire_delay, 0.001)
	_world.player_pos = Vector2(200, 520)
	for i in int(ceil((CABLE.fire_delay + 0.2) / DT)):
		cable.tick(DT, _world)
		if emitter.shots_fired > 0:
			break
	assert_eq(emitter.shots_fired, 1, "the cable snake fires after its delay")
	assert_eq(_field.count(BulletField.Team.ENEMY), CABLE_SHOT.count,
		"one cable volley is a single shot")
	var pool := _field.pools[BulletField.Team.ENEMY]
	var to_player := (_world.player_pos - cable.position).normalized()
	assert_almost_eq(pool.vel[0].length(), CABLE_SHOT.speed, 0.001,
		"the cable shot keeps its fast speed")
	assert_gt(pool.vel[0].normalized().dot(to_player), 0.999,
		"the cable shot aims straight at the player")


func test_steam_vent_is_defined() -> void:
	assert_eq(STEAM.id, &"steam_vent")
	assert_eq(STEAM.move.kind, MoveDef.Kind.SCROLL, "the vent rides the floor")
	assert_almost_eq(STEAM.fire_interval, 2.5, 0.001, "it puffs about every 2.5 s")

	assert_eq(STEAM_SHOT.id, &"steam_vent_shot")
	assert_eq(STEAM_SHOT.shape, PatternDef.Shape.FAN, "the puff is a narrow fan")
	assert_eq(STEAM_SHOT.count, 3, "three bullets per puff")
	assert_false(STEAM_SHOT.aimed, "the puff is a fixed vertical burst")
	assert_almost_eq(fposmod(STEAM_SHOT.angle_deg, 360.0), 270.0, 0.001,
		"the puff points straight up")
	assert_lt(STEAM_SHOT.speed, 220.0, "the puff is a short, slow burst")
	assert_not_null(STEAM_SHOT.bullet, "the puff names its bullet")

	var e := _steam()
	var emitter := e.get_component(Emitter) as Emitter
	assert_not_null(emitter, "the steam vent has an Emitter")
	assert_almost_eq(emitter.interval, STEAM.fire_interval, 0.001)
	assert_almost_eq(emitter.initial_delay, STEAM.fire_delay, 0.001)

	for i in int(ceil((STEAM.fire_delay + 0.2) / DT)):
		e.tick(DT, _world)
		if emitter.shots_fired > 0:
			break
	assert_eq(emitter.shots_fired, 1, "the vent puffs once after its delay")
	assert_eq(_field.count(BulletField.Team.ENEMY), STEAM_SHOT.count,
		"one puff is a three-bullet burst")

	var pool := _field.pools[BulletField.Team.ENEMY]
	var up := Vector2.UP
	for i in STEAM_SHOT.count:
		assert_almost_eq(pool.vel[i].length(), STEAM_SHOT.speed, 0.001,
			"puff bullet %d keeps its speed" % i)
		assert_gt(pool.vel[i].normalized().dot(up), 0.95,
			"puff bullet %d rises in the short vertical fan" % i)


func test_hive_cell_is_defined() -> void:
	assert_eq(HIVE.id, &"hive_cell")
	assert_eq(HIVE.move.kind, MoveDef.Kind.LINEAR, "the hive cell drifts straight")
	assert_lt(HIVE.move.velocity.x, 0.0, "it drifts toward the player")
	assert_almost_eq(HIVE.hp, 1.8 * DART.hp, 0.001, "about 1.8 darts' hp")
	assert_true(HIVE.patterns.is_empty(), "it fires nothing while alive")
	assert_null(HIVE.death_spawn, "it releases no child enemy")
	assert_eq(HIVE.death_spawn_count, 0)

	var ring := HIVE.death_pattern
	assert_not_null(ring, "the hive cell has a death pattern")
	assert_eq(ring.shape, PatternDef.Shape.RING, "the death burst is a full ring")
	assert_gte(ring.count, 8, "the ring covers every direction")
	assert_not_null(ring.bullet, "the ring names its bullet")

	var e := _hive()
	assert_null(e.get_component(Emitter), "no live emitter without patterns")
	var burst := e.get_component(DeathBurst) as DeathBurst
	assert_not_null(burst, "the hive cell has a DeathBurst")
	assert_eq(burst.pattern, ring)
	e.tick(DT, _world)
	assert_eq(_field.count(BulletField.Team.ENEMY), 0, "it spawns nothing while alive")

	var health := e.health()
	health.damage(HIVE.hp + 1.0)
	assert_eq(_field.count(BulletField.Team.ENEMY), ring.count,
		"dying releases the whole ring")

	var pool := _field.pools[BulletField.Team.ENEMY]
	for i in ring.count:
		assert_almost_eq(pool.vel[i].length(), ring.speed, 0.001,
			"ring bullet %d keeps its speed" % i)
