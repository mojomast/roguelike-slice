extends GutTest
## ENM-22: two more data-only blood-level enemies. A Sickle Cell sweeps a wide
## arc and fires a short five-bullet crescent fan, and a Parasite is tiny fodder
## that arrives in loose swarms and weakly homes toward the player's lane.
## Neither enemy is wired into a stage; the .tres files drive every value.

const SICKLE: EnemyDef = preload("res://data/enemies/sickle_cell.tres")
const PARASITE: EnemyDef = preload("res://data/enemies/parasite.tres")
const SLASH: PatternDef = preload("res://data/patterns/sickle_slash.tres")
const DART: EnemyDef = preload("res://data/enemies/dart.tres")
const DT := 1.0 / 60.0
const SWARM_COUNT := 10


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


func _sickle(at: Vector2 = Vector2(1000, 300)) -> Entity:
	var e := EnemyFactory.build(SICKLE, at)
	add_child_autofree(e)
	return e


func _parasite(at: Vector2 = Vector2(1100, 300)) -> Entity:
	var e := EnemyFactory.build(PARASITE, at)
	add_child_autofree(e)
	return e


func _angle(pool: BulletPool, slot: int) -> float:
	return fposmod(rad_to_deg(pool.vel[slot].angle()), 360.0)


func test_b35_blood_enemies_load_and_build() -> void:
	assert_eq(SICKLE.id, &"sickle_cell")
	assert_eq(PARASITE.id, &"parasite")
	for def: EnemyDef in [SICKLE, PARASITE]:
		assert_false(def.display_name.is_empty(), "%s names itself" % def.id)
		assert_false(def.sprite_key.is_empty(), "%s names a sprite key" % def.id)
		assert_gt(def.points, 0, "%s scores" % def.id)
		assert_null(def.death_pattern, "%s has no death volley" % def.id)

	assert_almost_eq(SICKLE.hp, 1.5 * DART.hp, 0.001, "the sickle cell has about 1.5 darts' hp")
	assert_lt(PARASITE.hp, DART.hp, "the parasite is weaker than a dart")

	assert_eq(SICKLE.patterns, [SLASH], "the sickle cell carries the crescent slash")
	assert_eq(SICKLE.move.kind, MoveDef.Kind.SINE, "the sickle cell drifts on an arc")
	assert_gt(SICKLE.move.amplitude, 0.0, "the arc has real height")
	assert_lt(SICKLE.move.frequency, 1.0, "the wide drift is slow")

	assert_true(PARASITE.patterns.is_empty(), "the parasite carries no bullets")
	assert_eq(PARASITE.move.kind, MoveDef.Kind.HOMING_Y, "the parasite homes")
	assert_gt(PARASITE.move.homing_rate, 0.0, "the weak homing still steers")
	assert_lt(PARASITE.move.homing_rate, 1.0, "the homing is weak")
	assert_lt(PARASITE.size.x, DART.size.x, "a parasite is a tiny body")
	assert_lt(PARASITE.size.y, DART.size.y, "a parasite is a tiny body")

	var sickle := _sickle()
	var parasite := _parasite()
	for e: Entity in [sickle, parasite]:
		assert_eq(e.team, Entity.Team.ENEMY)
		assert_not_null(e.health(), "%s has health" % e.entity_id)
		assert_not_null(e.get_component(Hitbox), "%s has a hitbox" % e.entity_id)
		assert_not_null(e.get_component(Mover), "%s moves" % e.entity_id)
		assert_not_null(e.get_component(SkinnedSprite), "%s draws a sprite" % e.entity_id)
	assert_not_null(sickle.get_component(Emitter), "the sickle cell fires its slash")
	assert_null(parasite.get_component(Emitter), "a bulletless parasite has no emitter")

	assert_eq(sickle.entity_id, &"sickle_cell")
	assert_eq(parasite.entity_id, &"parasite")
	assert_almost_eq(sickle.health().max_hp, SICKLE.hp, 0.001)
	assert_almost_eq(parasite.health().max_hp, PARASITE.hp, 0.001)
	var sickle_hitbox := sickle.get_component(Hitbox) as Hitbox
	var parasite_hitbox := parasite.get_component(Hitbox) as Hitbox
	assert_almost_eq(sickle_hitbox.radius, SICKLE.hitbox_radius, 0.001)
	assert_almost_eq(parasite_hitbox.radius, PARASITE.hitbox_radius, 0.001)


func test_sickle_cell_fires_a_crescent_slash() -> void:
	assert_eq(SLASH.id, &"sickle_slash")
	assert_eq(SLASH.shape, PatternDef.Shape.FAN, "the slash is a crescent fan")
	assert_eq(SLASH.count, 5, "five bullets make the crescent")
	assert_not_null(SLASH.bullet, "the slash names its bullet")
	assert_gt(SLASH.spread_deg, 0.0, "the crescent has width")
	assert_lt(SLASH.spread_deg, 90.0, "the crescent stays short")
	assert_true(SLASH.aimed, "the slash opens toward the player")
	assert_gt(SLASH.bullet.turn_rate, 0.0, "the bullets curve into the crescent")

	var e := _sickle(Vector2(1000, 300))
	var emitter := e.get_component(Emitter) as Emitter
	assert_not_null(emitter, "the sickle cell has an Emitter")
	assert_almost_eq(emitter.interval, SICKLE.fire_interval, 0.001)

	var start_y := e.position.y
	for i in int(ceil((SICKLE.fire_delay + 0.5) / DT)):
		e.tick(DT, _world)
		if emitter.shots_fired > 0:
			break
	assert_eq(emitter.shots_fired, 1, "the sickle cell fires once after its delay")
	assert_gt(absf(e.position.y - start_y), 1.0, "its arc carries it off the baseline")
	assert_eq(_field.count(BulletField.Team.ENEMY), SLASH.count,
		"one slash is five bullets")

	var pool := _field.pools[BulletField.Team.ENEMY]
	var aim := rad_to_deg((_world.player_pos - e.global_position).angle())
	for i in SLASH.count:
		assert_almost_eq(pool.vel[i].length(), SLASH.speed, 1.0,
			"crescent bullet %d keeps its speed" % i)
		var rel := wrapf(_angle(pool, i) - aim, -180.0, 180.0)
		var expected := -SLASH.spread_deg * 0.5 + SLASH.spread_deg * i / (SLASH.count - 1)
		assert_almost_eq(rel, expected, 0.75, "crescent bullet %d holds its fan slot" % i)

	var spawned_before := _field.count(BulletField.Team.ENEMY)
	for i in int(ceil((SICKLE.fire_interval + 0.5) / DT)):
		e.tick(DT, _world)
		if emitter.shots_fired > 1:
			break
	assert_eq(emitter.shots_fired, 2, "the sickle cell fires a second slash")
	assert_eq(_field.count(BulletField.Team.ENEMY) - spawned_before, SLASH.count,
		"the second slash is another five bullets")


func test_parasites_swarm_in_numbers() -> void:
	var group: Array[Entity] = []
	var start_y: Array[float] = []
	for i in SWARM_COUNT:
		var y := 100.0 + 20.0 * i
		group.append(_parasite(Vector2(1200, y)))
		start_y.append(y)

	var start_x := group[0].position.x
	for i in 180:
		for e in group:
			e.tick(DT, _world)

	var weak_step := PARASITE.move.homing_rate * 60.0 * 180.0 * DT
	for i in group.size():
		var e := group[i]
		assert_almost_eq(e.position.x, start_x + PARASITE.move.velocity.x * 180.0 * DT, 0.5,
			"parasite %d flies left at the data speed" % i)
		assert_almost_eq(e.position.y - start_y[i], weak_step, 0.75,
			"parasite %d drifts weakly toward the player's lane" % i)
		if i > 0:
			assert_gt(e.position.y - group[i - 1].position.y, 0.5,
				"the loose swarm keeps its spacing")
	assert_eq(_field.count(BulletField.Team.ENEMY), 0, "parasites never fire")

	var below := _parasite(Vector2(1100, 600))
	for i in 60:
		below.tick(DT, _world)
	assert_lt(below.position.y, 600.0, "a parasite below the player homes upward")
	assert_almost_eq(below.position.y, 600.0 - PARASITE.move.homing_rate * 60.0,
		0.75, "its weak homing covers only a short distance per second")
