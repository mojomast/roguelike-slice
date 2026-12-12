extends GutTest
## ENM-8: a Shieldbearer is an EnemyDef with a front shield arc. Player shots
## whose travel direction enters that arc are absorbed; shots from behind,
## above or below still damage. Enemies with arc 0 keep their old behaviour.

const SHIELDBEARER: EnemyDef = preload("res://data/enemies/shieldbearer.tres")
const DART: EnemyDef = preload("res://data/enemies/dart.tres")
const SHOT: BulletDef = preload("res://data/bullets/player_shot.tres")
const SHOT_SPEED := 600.0

var _world: GameWorld


func before_each() -> void:
	_world = add_child_autofree(GameWorld.new()) as GameWorld
	_world.set_physics_process(false)


func _deploy(def: EnemyDef, at: Vector2) -> Entity:
	var e := EnemyFactory.build(def, at)
	_world.enemies_root.add_child(e)
	for hb in e.get_components(Hitbox):
		(hb as Hitbox).attach(_world.combat)
	_world.ctx.enemies.append(e)
	return e


func _fire(at: Vector2, velocity: Vector2) -> void:
	assert_true(_world.bullets.spawn(SHOT, at, velocity, BulletField.Team.PLAYER),
		"the test shot spawned")


func _child_names(e: Entity) -> Array[String]:
	var names: Array[String] = []
	for c in e.get_children():
		names.append(String(c.name))
	return names


func test_front_shield_blocks_frontal_shots() -> void:
	assert_eq(SHIELDBEARER.id, &"shieldbearer")
	assert_almost_eq(SHIELDBEARER.front_shield_arc, 100.0, 0.001)
	assert_eq(SHIELDBEARER.front_shield_spark, &"hit_spark")
	assert_almost_eq(SHIELDBEARER.hp, 4.0 * DART.hp, 0.001, "about four darts' hp")
	assert_gt(SHIELDBEARER.points, DART.points, "it scores more than a dart")
	assert_eq(SHIELDBEARER.move.kind, MoveDef.Kind.STOP_AND_GO, "it stops and holds")
	assert_almost_eq(SHIELDBEARER.fire_interval, 1.6, 0.001)
	assert_false(SHIELDBEARER.patterns.is_empty(), "it fires an aimed shot")

	var e := _deploy(SHIELDBEARER, Vector2(900, 300))
	var health := e.health()
	var full := health.hp
	_fire(Vector2(880, 300), Vector2(SHOT_SPEED, 0))
	_world._resolve_player_shots()
	assert_eq(_world.bullets.count(BulletField.Team.PLAYER), 0, "the shot is removed")
	assert_almost_eq(health.hp, full, 0.001, "a frontal shot deals no damage")


func test_shots_from_behind_or_above_hit() -> void:
	var e := _deploy(SHIELDBEARER, Vector2(900, 300))
	var health := e.health()
	var full := health.hp

	_fire(Vector2(920, 300), Vector2(-SHOT_SPEED, 0))
	_world._resolve_player_shots()
	assert_lt(health.hp, full, "a shot from behind damages the shieldbearer")
	assert_eq(_world.bullets.count(BulletField.Team.PLAYER), 0, "the hit consumes the shot")

	var after_behind := health.hp
	_fire(Vector2(900, 280), Vector2(0, SHOT_SPEED))
	_world._resolve_player_shots()
	assert_lt(health.hp, after_behind, "a shot from above damages the shieldbearer")
	assert_eq(_world.bullets.count(BulletField.Team.PLAYER), 0, "the hit consumes the shot")


func test_enemies_without_shield_unchanged() -> void:
	assert_eq(DART.front_shield_arc, 0.0, "a dart has no shield")
	var dart := _deploy(DART, Vector2(900, 300))
	assert_eq(_child_names(dart), ["Sprite", "Health", "Mover", "Hitbox"],
		"an arcless def keeps its component set")
	var health := dart.health()
	var full := health.hp
	_fire(Vector2(880, 300), Vector2(SHOT_SPEED, 0))
	_world._resolve_player_shots()
	assert_lt(health.hp, full, "an arcless enemy takes the frontal hit")
	assert_eq(_world.bullets.count(BulletField.Team.PLAYER), 0, "the hit consumes the shot")

	for def: EnemyDef in ResourceDirectory.load_all("res://data/enemies"):
		if def.front_shield_arc > 0.0:
			assert_eq(def.id, &"shieldbearer", "only the shieldbearer ships a shield")
