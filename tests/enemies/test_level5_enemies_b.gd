extends GutTest
## ENM-L5B: three data-only level 5 enemies. A Nerve Spitter homes weakly and
## spits two-bullet bursts, a Bone Turret parks and fires a slow aimed three-way,
## and a Forge Drone flies straight left in loose swarms without shooting. None
## of them is wired into a stage.

const NERVE: EnemyDef = preload("res://data/enemies/nerve_spitter.tres")
const BONE: EnemyDef = preload("res://data/enemies/bone_turret.tres")
const FORGE: EnemyDef = preload("res://data/enemies/forge_drone.tres")
const DART: EnemyDef = preload("res://data/enemies/dart.tres")
const NERVE_SHOT: PatternDef = preload("res://data/patterns/nerve_spitter_shot.tres")
const BONE_SHOT: PatternDef = preload("res://data/patterns/bone_turret_shot.tres")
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


func _nerve(at: Vector2 = Vector2(1000, 280)) -> Entity:
	var e := EnemyFactory.build(NERVE, at)
	add_child_autofree(e)
	return e


func _bone(at: Vector2 = Vector2(1100, 360)) -> Entity:
	var e := EnemyFactory.build(BONE, at)
	add_child_autofree(e)
	return e


func _forge(at: Vector2 = Vector2(1000, 300)) -> Entity:
	var e := EnemyFactory.build(FORGE, at)
	add_child_autofree(e)
	return e


func test_level5_b_enemies_load_and_build() -> void:
	assert_eq(NERVE.id, &"nerve_spitter")
	assert_eq(BONE.id, &"bone_turret")
	assert_eq(FORGE.id, &"forge_drone")
	assert_ne(NERVE.id, BONE.id)
	assert_ne(NERVE.id, FORGE.id)
	assert_ne(BONE.id, FORGE.id)

	for def: EnemyDef in [NERVE, BONE, FORGE]:
		assert_false(def.display_name.is_empty(), "%s names itself" % def.id)
		assert_false(def.sprite_key.is_empty(), "%s names a sprite key" % def.id)
		assert_gt(def.points, 0, "%s scores" % def.id)

	assert_almost_eq(NERVE.hp, 2.0 * DART.hp, 0.001, "the nerve spitter has about 2 darts' hp")
	assert_almost_eq(BONE.hp, 4.0 * DART.hp, 0.001, "the bone turret has about 4 darts' hp")
	assert_almost_eq(FORGE.hp, 1.0 * DART.hp, 0.001, "the forge drone has about 1 dart's hp")

	assert_eq(NERVE.move.kind, MoveDef.Kind.HOMING_Y, "the nerve spitter homes")
	assert_eq(BONE.move.kind, MoveDef.Kind.STOP_AND_GO, "the bone turret parks")
	assert_eq(FORGE.move.kind, MoveDef.Kind.LINEAR, "the forge drone flies straight")

	assert_eq(NERVE.patterns, [NERVE_SHOT], "the nerve spitter carries its burst")
	assert_eq(BONE.patterns, [BONE_SHOT], "the bone turret carries its volley")
	assert_true(FORGE.patterns.is_empty(), "the forge drone carries no bullets")

	assert_eq(NERVE_SHOT.id, &"nerve_spitter_shot")
	assert_eq(NERVE_SHOT.shape, PatternDef.Shape.FAN, "the burst is a narrow fan")
	assert_eq(NERVE_SHOT.count, 2, "two bullets per burst")
	assert_true(NERVE_SHOT.aimed, "the burst aims at the player")
	assert_not_null(NERVE_SHOT.bullet, "the burst names its bullet")

	assert_eq(BONE_SHOT.id, &"bone_turret_shot")
	assert_eq(BONE_SHOT.shape, PatternDef.Shape.FAN, "the turret volley is a fan")
	assert_eq(BONE_SHOT.count, 3, "three bullets per volley")
	assert_true(BONE_SHOT.aimed, "the volley aims at the player")
	assert_lt(BONE_SHOT.speed, 200.0, "the volley is slow")
	assert_not_null(BONE_SHOT.bullet, "the volley names its bullet")
	assert_almost_eq(BONE.fire_interval, 2.8, 0.001, "it fires about every 2.8 s")

	var nerve := _nerve()
	var bone := _bone()
	var forge := _forge()
	for e: Entity in [nerve, bone, forge]:
		assert_eq(e.team, Entity.Team.ENEMY)
		assert_not_null(e.health(), "%s has health" % e.entity_id)
		assert_not_null(e.get_component(Hitbox), "%s has a hitbox" % e.entity_id)
		assert_not_null(e.get_component(Mover), "%s moves" % e.entity_id)
		assert_not_null(e.get_component(SkinnedSprite), "%s draws a sprite" % e.entity_id)
	assert_not_null(nerve.get_component(Emitter), "the nerve spitter fires")
	assert_not_null(bone.get_component(Emitter), "the bone turret fires")
	assert_null(forge.get_component(Emitter), "a bulletless forge drone has no emitter")

	assert_eq(nerve.entity_id, &"nerve_spitter")
	assert_eq(bone.entity_id, &"bone_turret")
	assert_eq(forge.entity_id, &"forge_drone")
	assert_almost_eq(nerve.health().max_hp, NERVE.hp, 0.001)
	assert_almost_eq(bone.health().max_hp, BONE.hp, 0.001)
	assert_almost_eq(forge.health().max_hp, FORGE.hp, 0.001)


func test_nerve_spitter_is_defined() -> void:
	assert_eq(NERVE.id, &"nerve_spitter")
	assert_eq(NERVE.display_name, "Nerve Spitter")
	assert_lt(NERVE.move.velocity.x, 0.0, "it flies left")
	assert_gt(NERVE.move.homing_rate, 0.0, "it steers toward the player")
	assert_lt(NERVE.move.homing_rate, 1.5, "the homing is weak")

	var nerve := _nerve()
	var start := nerve.position
	_world.player_pos = Vector2(200, 560)
	var start_gap := absf(start.y - _world.player_pos.y)
	for i in 30:
		nerve.tick(DT, _world)

	assert_lt(nerve.position.x, start.x, "it advances left")
	assert_almost_eq(nerve.position.x, start.x + NERVE.move.velocity.x * 30.0 * DT, 1.0,
		"it keeps its data speed")
	assert_lt(absf(nerve.position.y - _world.player_pos.y), start_gap,
		"it closes the gap to the player's lane")
	assert_eq(_field.count(BulletField.Team.ENEMY), 0, "it has not fired yet")

	var emitter := nerve.get_component(Emitter) as Emitter
	for i in int(ceil((NERVE.fire_delay + 0.5) / DT)):
		nerve.tick(DT, _world)
		if emitter.shots_fired > 0:
			break
	assert_eq(emitter.shots_fired, 1, "it spits after its delay")
	assert_eq(_field.count(BulletField.Team.ENEMY), NERVE_SHOT.count,
		"one spit is a two-bullet burst")

	var pool := _field.pools[BulletField.Team.ENEMY]
	var to_player := (_world.player_pos - nerve.position).normalized()
	for i in NERVE_SHOT.count:
		assert_almost_eq(pool.vel[i].length(), NERVE_SHOT.speed, 1.0,
			"spit bullet %d keeps its speed" % i)
		assert_gt(pool.vel[i].normalized().dot(to_player), 0.98,
			"spit bullet %d heads at the player" % i)


func test_forge_drone_is_defined() -> void:
	assert_eq(FORGE.id, &"forge_drone")
	assert_eq(FORGE.display_name, "Forge Drone")
	assert_eq(FORGE.move.kind, MoveDef.Kind.LINEAR, "it does not weave or park")
	assert_lt(FORGE.move.velocity.x, 0.0, "it flies left")
	assert_almost_eq(FORGE.move.velocity.y, 0.0, 0.001, "it holds its lane")
	assert_almost_eq(FORGE.hp, DART.hp, 0.001, "it is dart-tough")
	assert_true(FORGE.patterns.is_empty(), "it never shoots")

	var forge := _forge()
	assert_null(forge.get_component(Emitter), "it carries no emitter")
	var start := forge.position
	for i in 60:
		forge.tick(DT, _world)

	assert_lt(forge.position.x, start.x, "it flies left")
	assert_almost_eq(forge.position.x, start.x + FORGE.move.velocity.x * 60.0 * DT, 1.0,
		"it flies straight at its data speed")
	assert_almost_eq(forge.position.y, start.y, 0.001, "it keeps a straight lane")
	assert_eq(_field.count(BulletField.Team.ENEMY), 0, "it never fires")
