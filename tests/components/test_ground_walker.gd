extends GutTest
## ENM-2: ground walker and hatch enemies built as bespoke scenes from the
## shared components through EnemyDef.scene.

const WALKER: EnemyDef = preload("res://data/enemies/walker.tres")
const HATCH: EnemyDef = preload("res://data/enemies/hatch.tres")
const DT := 1.0 / 60.0
const FLOOR_Y := 640.0

var combat: CombatSpace
var field: BulletField


func before_each() -> void:
	combat = CombatSpace.new()
	field = BulletField.new()
	field.setup(combat)


func after_each() -> void:
	field.dispose()
	field.free()
	combat.dispose()


func _world(player_x: float = 200.0) -> WorldContext:
	var world := WorldContext.new()
	world.combat = combat
	world.bullets = field
	world.player_pos = Vector2(player_x, 360)
	return world


func test_walker_stays_on_floor() -> void:
	var walker := EnemyFactory.build(WALKER, Vector2(900, 300))
	add_child_autofree(walker)
	var feet := walker.get_component(GroundWalker) as GroundWalker
	assert_not_null(feet, "the walker scene carries a GroundWalker")
	var world := _world()
	walker.tick(DT, world)
	assert_almost_eq(walker.position.y, FLOOR_Y, 0.01, "snaps to the floor on the first step")
	for i in 60:
		walker.tick(DT, world)
		assert_almost_eq(walker.position.y, FLOOR_Y, 0.01, "hugs the floor while walking")

	feet.hop()
	walker.tick(DT, world)
	assert_true(feet.airborne, "hop leaves the floor")
	assert_lt(walker.position.y, FLOOR_Y)
	for i in 60:
		walker.tick(DT, world)
	assert_false(feet.airborne, "gravity brings it back down")
	assert_almost_eq(walker.position.y, FLOOR_Y, 0.01, "lands on the floor")


func test_walker_turns_toward_player() -> void:
	var walker := EnemyFactory.build(WALKER, Vector2(900, FLOOR_Y))
	add_child_autofree(walker)
	var feet := walker.get_component(GroundWalker) as GroundWalker
	var sprite := walker.get_node("Sprite") as SkinnedSprite
	var world := _world(200.0)

	walker.tick(DT, world)
	assert_eq(feet.facing, -1, "walks left toward a player on the left")
	assert_true(sprite.flip_h, "art faces left")
	var left_x := walker.position.x
	assert_lt(left_x, 900.0)

	world.player_pos = Vector2(1200, 360)
	walker.tick(DT, world)
	assert_eq(feet.facing, 1, "turns around once the player is to the right")
	assert_false(sprite.flip_h, "art faces right")
	assert_gt(walker.position.x, left_x)


func test_hatch_only_fires_when_open() -> void:
	var hatch := EnemyFactory.build(HATCH, Vector2(900, FLOOR_Y))
	add_child_autofree(hatch)
	var gate := hatch.get_component(HatchGate) as HatchGate
	var emitter := hatch.get_component(Emitter) as Emitter
	assert_not_null(gate, "the hatch scene carries a HatchGate")
	assert_not_null(emitter, "the hatch scene carries an Emitter")
	assert_false(gate.is_open)
	assert_false(emitter.enabled, "a closed hatch starts with its emitter off")

	var world := _world()
	for i in 60:
		hatch.tick(DT, world)
	assert_eq(field.count(BulletField.Team.ENEMY), 0, "a closed hatch fires nothing")

	var guard := 0
	while not gate.is_open and guard < 600:
		hatch.tick(DT, world)
		guard += 1
	assert_true(gate.is_open, "the hatch cycles open")
	assert_true(emitter.enabled, "an open hatch enables its emitter")

	var before := field.count(BulletField.Team.ENEMY)
	for i in 36:
		hatch.tick(DT, world)
	assert_gt(field.count(BulletField.Team.ENEMY), before, "an open hatch fires the fan")

	guard = 0
	while gate.is_open and guard < 600:
		hatch.tick(DT, world)
		guard += 1
	assert_false(gate.is_open, "the hatch cycles closed again")
	assert_false(emitter.enabled, "a closed hatch switches its emitter off")
	var settled := field.count(BulletField.Team.ENEMY)
	for i in 120:
		hatch.tick(DT, world)
	assert_eq(field.count(BulletField.Team.ENEMY), settled, "no shots while closed")


func test_scenes_use_shared_components() -> void:
	assert_not_null(WALKER.scene, "walker def points at a bespoke scene")
	assert_not_null(HATCH.scene, "hatch def points at a bespoke scene")

	var walker: Entity = WALKER.scene.instantiate()
	add_child_autofree(walker)
	assert_true(walker is Entity)
	assert_not_null(walker.get_component(SkinnedSprite))
	assert_not_null(walker.get_component(Health))
	assert_not_null(walker.get_component(Hitbox))
	assert_not_null(walker.get_component(GroundWalker))
	assert_not_null(walker.get_component(Mover), "GroundWalker fills the Mover slot")
	assert_null(walker.get_component(Emitter), "the walker never shoots")
	assert_almost_eq(walker.health().max_hp, WALKER.hp, 0.001, "scene health mirrors the def")

	var hatch: Entity = HATCH.scene.instantiate()
	add_child_autofree(hatch)
	assert_true(hatch is Entity)
	assert_not_null(hatch.get_component(SkinnedSprite))
	assert_not_null(hatch.get_component(Health))
	assert_not_null(hatch.get_component(Hitbox))
	assert_not_null(hatch.get_component(Mover))
	assert_not_null(hatch.get_component(HatchGate))
	var emitter := hatch.get_component(Emitter) as Emitter
	assert_not_null(emitter, "the hatch fires through a shared Emitter")
	assert_eq(emitter.patterns.size(), 1)
	assert_eq(emitter.patterns[0].id, &"hatch_fan")
	assert_almost_eq(hatch.health().max_hp, HATCH.hp, 0.001, "scene health mirrors the def")
