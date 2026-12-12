extends GutTest
## ENM-11: the Swarmling is a data-only fodder enemy meant to arrive in big
## groups. It is a fast SINE weaver with 1 HP, a small hitbox and no bullets.

const SWARMLING: EnemyDef = preload("res://data/enemies/swarmling.tres")
const DT := 1.0 / 60.0


func _swarmling(at: Vector2 = Vector2(1000, 300)) -> Entity:
	var e := EnemyFactory.build(SWARMLING, at)
	add_child_autofree(e)
	return e


func test_swarmling_loads_and_builds() -> void:
	assert_eq(SWARMLING.id, &"swarmling")
	assert_eq(SWARMLING.display_name, "Swarmling")
	assert_false(SWARMLING.sprite_key.is_empty(), "the swarmling names a sprite key")
	assert_almost_eq(SWARMLING.size.x, 32.0, 0.001, "tiny body")
	assert_almost_eq(SWARMLING.size.y, 32.0, 0.001, "tiny body")
	assert_true(SWARMLING.patterns.is_empty(), "the swarmling carries no bullets")
	assert_null(SWARMLING.drop, "fodder drops nothing")
	assert_not_null(SWARMLING.move, "the swarmling moves")
	assert_eq(SWARMLING.move.kind, MoveDef.Kind.SINE, "it weaves")
	assert_almost_eq(SWARMLING.move.velocity.x, -320.0, 0.001, "fast, flying left")

	var e := _swarmling()
	assert_eq(e.def, SWARMLING)
	assert_eq(e.entity_id, &"swarmling")
	assert_eq(e.team, Entity.Team.ENEMY)
	assert_eq(e.points, SWARMLING.points)

	var health := e.get_component(Health) as Health
	assert_not_null(health, "swarmling has health")
	assert_almost_eq(health.max_hp, 1.0, 0.001)
	var hitbox := e.get_component(Hitbox) as Hitbox
	assert_not_null(hitbox, "swarmling has a hitbox")
	assert_almost_eq(hitbox.radius, 8.0, 0.001, "small hitbox")
	assert_not_null(e.get_component(Mover), "swarmling moves")
	assert_not_null(e.get_component(SkinnedSprite), "swarmling has a sprite")
	assert_null(e.get_component(Emitter), "a bulletless swarmling has no emitter")
	assert_null(e.get_component(DropOnDeath), "the swarmling drops nothing")


func test_swarmling_weaves_fast() -> void:
	assert_almost_eq(SWARMLING.move.amplitude, 40.0, 0.001)
	assert_almost_eq(SWARMLING.move.frequency, 2.5, 0.001)

	var world := WorldContext.new()
	world.player_pos = Vector2(200, 360)
	var e := _swarmling()
	var start := e.position

	# A quarter of a 2.5 Hz cycle is 0.1 s: the weave is at its +amplitude peak.
	for i in 6:
		e.tick(DT, world)
	assert_almost_eq(e.position.x, start.x + SWARMLING.move.velocity.x * 6.0 * DT, 0.5,
		"flies left at the data speed")
	assert_almost_eq(e.position.y, start.y + SWARMLING.move.amplitude, 1.0,
		"a quarter cycle reaches the sine peak")

	# Finish one full cycle (1 / 2.5 s) and it returns to its starting line.
	for i in 54:
		e.tick(DT, world)
	assert_almost_eq(e.position.x, start.x + SWARMLING.move.velocity.x, 0.5,
		"one second of travel")
	assert_almost_eq(e.position.y, start.y, 1.0,
		"a full cycle returns to the base line")


func test_swarmling_is_fragile() -> void:
	assert_almost_eq(SWARMLING.hp, 1.0, 0.001, "one hit kills")
	assert_lt(SWARMLING.points, 100, "cheap fodder, worth less than a dart")
	assert_lt(SWARMLING.hitbox_radius, 14.0, "a smaller hitbox than a dart")

	var e := _swarmling()
	var health := e.get_component(Health) as Health
	assert_not_null(health, "swarmling has health")
	assert_almost_eq(health.hp, 1.0, 0.001)
	assert_true(health.damage(1.0), "a single shot kills the swarmling")
	assert_true(health.is_dead, "it is dead after one hit")
	assert_false(health.damage(1.0), "a dead swarmling takes no more damage")
