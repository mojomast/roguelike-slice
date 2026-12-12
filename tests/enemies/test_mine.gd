extends GutTest
## ENM-4: a Mine is an ordinary EnemyDef plus an optional death_pattern. The
## DeathBurst component fires that pattern once from the enemy's position when
## its Health dies; enemies without the field keep their old component set.

const MINE: EnemyDef = preload("res://data/enemies/mine.tres")
const DT := 1.0 / 60.0

var combat: CombatSpace
var field: BulletField
var world: WorldContext


func before_each() -> void:
	combat = CombatSpace.new()
	field = BulletField.new()
	field.setup(combat)
	world = WorldContext.new()
	world.bullets = field
	world.player_pos = Vector2(200, 360)


func after_each() -> void:
	field.dispose()
	field.free()
	combat.dispose()


func _child_names(e: Entity) -> Array[String]:
	var names: Array[String] = []
	for c in e.get_children():
		names.append(String(c.name))
	return names


func test_death_pattern_fires_on_death() -> void:
	var mine := EnemyFactory.build(MINE, Vector2(800, 300))
	add_child_autofree(mine)
	var burst := mine.get_component(DeathBurst) as DeathBurst
	assert_not_null(burst, "the mine carries a DeathBurst")
	assert_not_null(MINE.death_pattern, "the mine names a death pattern")

	mine.tick(DT, world)
	assert_eq(field.count(BulletField.Team.ENEMY), 0, "nothing fires before death")

	var expected := MINE.death_pattern.bullets_at_rank(world.rank)
	assert_true(mine.health().damage(mine.health().max_hp), "the mine died")
	assert_eq(field.count(BulletField.Team.ENEMY), expected,
		"death fires the whole ring")
	assert_true(burst.done, "the burst reports finished")

	mine.health().damage(1.0)
	assert_eq(field.count(BulletField.Team.ENEMY), expected,
		"the death volley never fires twice")


func test_enemies_without_death_pattern_unchanged() -> void:
	var dart: EnemyDef = load("res://data/enemies/dart.tres")
	assert_null(dart.death_pattern)
	var e := EnemyFactory.build(dart, Vector2(900, 300))
	add_child_autofree(e)
	assert_eq(_child_names(e), ["Sprite", "Health", "Mover", "Hitbox"],
		"a def without death_pattern keeps its component set")
	assert_null(e.get_component(DeathBurst), "no death_pattern, no DeathBurst")

	var carrier: EnemyDef = load("res://data/enemies/carrier.tres")
	assert_null(carrier.death_pattern)
	var c := EnemyFactory.build(carrier, Vector2(900, 300))
	add_child_autofree(c)
	assert_eq(_child_names(c), ["Sprite", "Health", "Mover", "Hitbox", "Drop", "Spawner"],
		"a carrier keeps its exact components")
	assert_null(c.get_component(DeathBurst))

	for def: EnemyDef in ResourceDirectory.load_all("res://data/enemies"):
		if def.death_pattern != null:
			continue
		var built := EnemyFactory.build(def, Vector2(900, 300))
		add_child_autofree(built)
		assert_null(built.get_component(DeathBurst), "%s has no DeathBurst" % def.id)


func test_mine_def_is_data_driven() -> void:
	assert_eq(MINE.id, &"mine")
	assert_eq(MINE.sprite_key, "enemy_mine")
	assert_almost_eq(MINE.hp, 3.0, 0.001)
	assert_eq(MINE.points, 120)
	assert_almost_eq(MINE.hitbox_radius, 16.0, 0.001)
	assert_eq(MINE.death_vfx, &"explode_medium")
	assert_true(MINE.patterns.is_empty(), "the mine has no fire pattern of its own")

	assert_not_null(MINE.move, "the mine drifts")
	assert_eq(MINE.move.kind, MoveDef.Kind.SINE)
	assert_lt(MINE.move.velocity.x, 0.0, "it drifts left")
	assert_gt(MINE.move.amplitude, 0.0, "it bobs on a gentle sine")

	var pattern := MINE.death_pattern
	assert_not_null(pattern, "the pattern lives in data")
	assert_eq(pattern.id, &"mine_burst")
	assert_eq(pattern.shape, PatternDef.Shape.RING)
	assert_eq(pattern.count, 8)
	assert_not_null(pattern.bullet)
	assert_lt(pattern.speed, PatternDef.new().speed, "the ring is slow")

	var mine := EnemyFactory.build(MINE, Vector2(900, 300))
	add_child_autofree(mine)
	var burst := mine.get_component(DeathBurst) as DeathBurst
	assert_not_null(burst, "the factory reads death_pattern from data")
	assert_eq(burst.pattern, pattern)
