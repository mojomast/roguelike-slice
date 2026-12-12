extends GutTest
## ENM-7: the Bomber crosses the top of the screen and drops slow bombs that
## start near-still and accelerate downward. Data only: the .tres drives every
## value.

const BOMBER: EnemyDef = preload("res://data/enemies/bomber.tres")
const DROP: PatternDef = preload("res://data/patterns/bomber_drop.tres")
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


func _bomber(at: Vector2 = Vector2(1100, 100)) -> Entity:
	var e := EnemyFactory.build(BOMBER, at)
	add_child_autofree(e)
	return e


func test_bomber_loads_and_builds() -> void:
	assert_eq(BOMBER.id, &"bomber")
	assert_eq(BOMBER.display_name, "Bomber")
	assert_false(BOMBER.sprite_key.is_empty(), "the bomber names a sprite key")
	assert_almost_eq(BOMBER.hp, 4.0, 0.001, "medium hp: four darts' worth")
	assert_false(BOMBER.patterns.is_empty(), "the bomber carries a bomb pattern")
	assert_eq(BOMBER.fire_interval, 1.1, "it drops about every 1.1 s")

	var e := _bomber()
	assert_eq(e.def, BOMBER)
	assert_eq(e.entity_id, &"bomber")
	assert_eq(e.team, Entity.Team.ENEMY)
	assert_eq(e.points, 200)

	var health := e.get_component(Health) as Health
	assert_not_null(health, "the bomber has health")
	assert_almost_eq(health.max_hp, 4.0, 0.001)
	var hitbox := e.get_component(Hitbox) as Hitbox
	assert_not_null(hitbox, "the bomber has a hitbox")
	assert_almost_eq(hitbox.radius, BOMBER.hitbox_radius, 0.001)
	assert_not_null(e.get_component(Mover), "the bomber moves")
	assert_not_null(e.get_component(Emitter), "the bomber drops bombs")


func test_bomber_drops_bombs_downward() -> void:
	assert_eq(DROP.id, &"bomber_drop")
	assert_eq(DROP.shape, PatternDef.Shape.SINGLE)
	assert_eq(DROP.count, 1, "one bomb per drop")
	assert_false(DROP.aimed, "the drop is a fixed straight-down pattern")
	assert_almost_eq(DROP.angle_deg, 90.0, 0.001, "90 degrees is straight down")
	assert_lt(DROP.speed, 100.0, "the bomb starts near-still")

	var bomb := DROP.bullet
	assert_not_null(bomb, "the pattern names its bomb")
	assert_gt(bomb.accel, 0.0, "the bomb accelerates")
	assert_gt(bomb.radius, 6.0, "the bomb is larger than a normal bullet")
	assert_gt(bomb.visual_size.x, 18.0, "the bomb draws large")

	var e := _bomber(Vector2(900, 108))
	var max_ticks := int(ceil((BOMBER.fire_delay + 0.3) / DT))
	for i in max_ticks:
		e.tick(DT, _world)

	assert_eq(_field.count(BulletField.Team.ENEMY), 1, "the bomber drops one bomb")
	var pool := _field.pools[BulletField.Team.ENEMY]
	var velocity := pool.vel[0]
	assert_almost_eq(velocity.x, 0.0, 0.001, "the bomb falls straight down")
	assert_gt(velocity.y, 0.0, "the bomb heads downward")
	var start_speed := velocity.length()
	assert_lt(start_speed, 100.0, "it leaves slowly")

	var start_y := pool.pos[0].y
	for i in 30:
		_field.step(DT)
	assert_gt(pool.vel[0].length(), start_speed + 50.0, "the bomb speeds up as it falls")
	assert_gt(pool.pos[0].y, start_y, "the bomb travels downward")


func test_bomber_flies_high() -> void:
	var move := BOMBER.move
	assert_not_null(move, "the bomber has a move recipe")
	assert_eq(move.kind, MoveDef.Kind.LINEAR, "it flies in a straight line")
	assert_lt(move.velocity.x, 0.0, "it flies right-to-left")
	assert_almost_eq(move.velocity.y, 0.0, 0.001, "it holds its altitude")

	var bounds := _world.bounds
	var start_y := bounds.size.y * 0.15
	var e := _bomber(Vector2(1100, start_y))
	var start_x := e.position.x
	for i in 60:
		e.tick(DT, _world)

	assert_lt(e.position.x, start_x, "the bomber crosses the screen leftward")
	assert_almost_eq(e.position.y, start_y, 0.001, "it does not change altitude")
	assert_lt(e.position.y, bounds.size.y * 0.25, "it stays in the top quarter")
