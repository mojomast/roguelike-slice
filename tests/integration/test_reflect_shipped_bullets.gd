extends GutTest
## Shipped enemy bullet defs carry an explicit ProjectileClass kind, and a real
## reflectable round comes back as a player shot when parried in reach.

const LAYOUT := preload("res://data/power_bar/classic.tres")
const ROUND := preload("res://data/bullets/enemy_round.tres")
const BULLET_DIR := "res://data/bullets"

const DT := GameWorld.DT


class ScriptedIntent:
	extends RefCounted

	var move := Vector2.ZERO
	var fire := false
	var bomb := false
	var parry := false
	var lock_on := false
	var charge := false

	func read(_world: WorldContext, _can_activate: bool) -> PlayerIntent:
		var intent := PlayerIntent.make(move, fire, false)
		intent.bomb = bomb
		intent.parry = parry
		intent.lock_on = lock_on
		intent.charge = charge
		bomb = false
		parry = false
		return intent


func before_each() -> void:
	InputSetup.ensure_actions()
	_release_inputs()


func after_each() -> void:
	_release_inputs()


func _release_inputs() -> void:
	for action in ["fire", "dash", "bomb", "power", "parry", "lock_on", "charge",
			"move_left", "move_right", "move_up", "move_down"]:
		if InputMap.has_action(action):
			Input.action_release(action)


func _world(intent: Variant) -> GameWorld:
	var world := GameWorld.new()
	add_child_autofree(world)
	world.set_physics_process(false)
	world.setup_run(LAYOUT, RuleSet.new(), 3, intent)
	var stage := StageDef.new()
	stage.id = &"reflect_shipped"
	stage.display_name = "Reflect"
	stage.duration = 60.0
	stage.scroll_speed = 0.0
	world.begin_sector(stage, world.ctx.rules, SeededRng.new(3), 0)
	return world


func test_shipped_reflectable_bullet_comes_back_as_a_player_shot() -> void:
	var intent := ScriptedIntent.new()
	var world := _world(intent)
	world.bullets.spawn(ROUND, world.player.global_position, Vector2.LEFT * 40.0, BulletField.Team.ENEMY)
	assert_eq(world.bullets.count(BulletField.Team.PLAYER), 0, "no player shots before the parry")
	intent.parry = true
	world.step(DT)
	assert_true(bool(world.feel.kit.last_parry.get("reflected", false)), "the shipped enemy round reflects")
	assert_eq(world.bullets.count(BulletField.Team.ENEMY), 0, "the enemy round is consumed")
	assert_eq(world.bullets.count(BulletField.Team.PLAYER), 1, "the reflected round comes back as a player shot")


func test_every_shipped_enemy_bullet_has_an_explicit_class() -> void:
	var dir := DirAccess.open(BULLET_DIR)
	assert_not_null(dir, "bullet data folder opens")
	if dir == null:
		return
	var seen := 0
	var reflectable := 0
	for file_name in dir.get_files():
		if not file_name.begins_with("enemy_") or not file_name.ends_with(".tres"):
			continue
		var def := load("%s/%s" % [BULLET_DIR, file_name]) as BulletDef
		assert_not_null(def, "%s loads as a BulletDef" % file_name)
		if def == null:
			continue
		seen += 1
		assert_true(ProjectileClass.ALL_KINDS.has(def.interaction),
				"%s has an explicit valid ProjectileClass kind" % file_name)
		if def.interaction == ProjectileClass.Kind.REFLECTABLE:
			reflectable += 1
	assert_eq(seen, 5, "all five shipped enemy bullet defs were checked")
	assert_gt(reflectable, 0, "at least one shipped enemy bullet is reflectable")
