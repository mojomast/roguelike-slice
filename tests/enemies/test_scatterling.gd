extends GutTest
## ENM-17: the Scatterling crosses on a SINE path and fires one slow 8-bullet
## ring when it dies. Data only: EnemyDef already carries a death_pattern, so
## the DeathBurst component releases the ring through the existing code.

const SCATTERLING: EnemyDef = preload("res://data/enemies/scatterling.tres")
const RING: PatternDef = preload("res://data/patterns/scatterling_ring.tres")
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


func _scatterling(at: Vector2 = Vector2(1000, 300)) -> Entity:
	var e := EnemyFactory.build(SCATTERLING, at)
	add_child_autofree(e)
	return e


func _child_names(e: Entity) -> Array[String]:
	var names: Array[String] = []
	for c in e.get_children():
		names.append(String(c.name))
	return names


func test_scatterling_loads_and_builds() -> void:
	assert_eq(SCATTERLING.id, &"scatterling")
	assert_eq(SCATTERLING.display_name, "Scatterling")
	assert_false(SCATTERLING.sprite_key.is_empty(), "the scatterling names a stand-in sprite")
	assert_almost_eq(SCATTERLING.hp, 1.5 * DART.hp, 0.001, "about 1.5 darts' hp")
	assert_eq(SCATTERLING.points, 120, "a modest score, a little above a dart")
	assert_true(SCATTERLING.patterns.is_empty(), "it has no fire pattern of its own")
	assert_null(SCATTERLING.drop, "it drops nothing")
	assert_eq(SCATTERLING.move.kind, MoveDef.Kind.SINE, "it crosses on a sine")
	assert_lt(SCATTERLING.move.velocity.x, 0.0, "it flies left")

	var e := _scatterling()
	assert_eq(e.def, SCATTERLING)
	assert_eq(e.entity_id, &"scatterling")
	assert_eq(e.team, Entity.Team.ENEMY)
	assert_eq(e.points, SCATTERLING.points)
	assert_eq(_child_names(e), ["Sprite", "Health", "Mover", "Hitbox", "DeathBurst"],
		"the factory composes the usual components plus the death burst")
	assert_null(e.get_component(Emitter), "no regular emitter")
	assert_not_null(e.get_component(Mover), "it moves")
	assert_not_null(e.get_component(SkinnedSprite), "it has a sprite")

	var health := e.get_component(Health) as Health
	assert_not_null(health, "the scatterling has health")
	assert_almost_eq(health.max_hp, 1.5, 0.001)
	var hitbox := e.get_component(Hitbox) as Hitbox
	assert_not_null(hitbox, "the scatterling has a hitbox")
	assert_almost_eq(hitbox.radius, SCATTERLING.hitbox_radius, 0.001)
	assert_not_null(e.get_component(DeathBurst), "its ring is a death burst")


func test_scatterling_weaves_in_a_sine() -> void:
	assert_almost_eq(SCATTERLING.move.amplitude, 60.0, 0.001)
	assert_almost_eq(SCATTERLING.move.frequency, 1.0, 0.001)

	var e := _scatterling()
	var start := e.position

	# A quarter of a 1 Hz cycle is 0.25 s: the weave is at its +amplitude peak.
	for i in 15:
		e.tick(DT, _world)
	assert_almost_eq(e.position.x, start.x + SCATTERLING.move.velocity.x * 0.25, 0.5,
		"flies left at the data speed")
	assert_almost_eq(e.position.y, start.y + SCATTERLING.move.amplitude, 1.0,
		"a quarter cycle reaches the sine peak")

	# Finish one full cycle (1 s) and it returns to its starting line.
	for i in 45:
		e.tick(DT, _world)
	assert_almost_eq(e.position.x, start.x + SCATTERLING.move.velocity.x, 0.5,
		"one second of travel")
	assert_almost_eq(e.position.y, start.y, 1.0,
		"a full cycle returns to the base line")


func test_scatterling_releases_a_slow_ring() -> void:
	assert_eq(RING.id, &"scatterling_ring")
	assert_eq(RING.shape, PatternDef.Shape.RING, "the death volley is a full ring")
	assert_eq(RING.count, 8, "eight bullets cover the circle")
	assert_almost_eq(RING.speed, 120.0, 0.001, "the ring is slow")
	assert_lt(RING.speed, PatternDef.new().speed, "slower than the default bullet")
	assert_not_null(RING.bullet, "the ring names its bullet")

	assert_eq(SCATTERLING.death_pattern, RING, "the ring lives in the enemy data")
	var e := _scatterling()
	var burst := e.get_component(DeathBurst) as DeathBurst
	assert_not_null(burst, "the factory reads death_pattern from data")
	assert_eq(burst.pattern, RING)

	e.tick(DT, _world)
	assert_eq(_field.count(BulletField.Team.ENEMY), 0, "nothing fires before death")

	var expected := RING.bullets_at_rank(_world.rank)
	assert_true(e.health().damage(e.health().max_hp), "the scatterling died")
	assert_eq(_field.count(BulletField.Team.ENEMY), expected,
		"death releases the whole 8-bullet ring")
	assert_true(burst.done, "the burst reports finished")

	e.health().damage(1.0)
	assert_eq(_field.count(BulletField.Team.ENEMY), expected,
		"the death ring never fires twice")
