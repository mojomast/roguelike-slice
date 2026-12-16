extends GutTest


func after_each() -> void:
	get_tree().paused = false


func test_last_life_continue_reapplies_radius_before_player_reattaches() -> void:
	var main := add_child_autofree(preload("res://src/core/main.tscn").instantiate()) as Node
	var rc := main.get_node("RunController") as RunController
	rc.profile.read_only = true
	rc.tutorial_pending = false
	rc.autoplay = false
	rc.start_run(40)
	var game := rc.world
	game.set_physics_process(false)
	var player := game.controller
	var box := player.hitbox
	var old_shape := box._shape
	var mask := CombatSpace.Layer.PLAYER_HURT
	assert_eq(game.combat.overlap_circle(box.global_position, 1.0, mask).size(), 1)
	game.lives = 1
	player.health.invulnerable_time = 0.0
	game.feel.kit.bombs.configure(0, 0)
	game._player_hit(game.player.global_position)
	assert_eq(game.lives, 0)
	assert_false(player.alive)
	assert_false(box.is_attached())
	assert_false(box._shape.is_valid())
	for tick in 180:
		game.step(GameWorld.DT)
		if rc.state == RunController.State.CONTINUE:
			break
	assert_eq(rc.state, RunController.State.CONTINUE)
	assert_true(game.combat.overlap_circle(box.global_position, 1.0, mask).is_empty())
	rc._accept_continue()
	assert_eq(rc.state, RunController.State.PLAYING)
	assert_eq(game.lives, ContinueRules.CONTINUE_LIVES)
	assert_false(box._shape.is_valid())
	assert_eq(box.radius, PlayerController.HITBOX_RADIUS * game.ctx.rules.f("hitbox_mult"))
	for tick in 120:
		game.step(GameWorld.DT)
		if player.alive:
			break
	assert_true(player.alive)
	assert_true(box.is_attached())
	assert_ne(box._shape, old_shape)
	var hits := game.combat.overlap_circle(box.global_position, 1.0, mask)
	assert_eq(hits.size(), 1)
	assert_eq(hits[0].collider_id, box.get_instance_id())
