extends GutTest


class Pilot:
	var intent := PlayerIntent.make(Vector2(1, -1), true, false)
	func read(_ctx: WorldContext, _buy: bool) -> PlayerIntent:
		return intent


func test_campaign_launch_and_return_all_five_levels() -> void:
	var main := preload("res://src/core/main.tscn").instantiate()
	add_child_autofree(main)
	var rc := main.get_node("RunController") as RunController
	rc.profile.read_only = true
	rc.tutorial_pending = false
	rc.autoplay = true
	var times := [73, 25, 25, 59, 59]
	for index in 5:
		rc._start_level = StringName("level_%d" % (index + 1))
		rc.start_run(7)
		var world := rc.world
		var tunnel := world.tunnel
		assert_eq(tunnel.level_id, rc._start_level)
		assert_eq(tunnel.enter_at, float(times[index]))
		world.set_intent_source(Pilot.new())
		# Hold one corner through the guardian's aimed shots. Supply a shield
		# to check damage carry independently of the fatal-return case below.
		world.controller.shield_hp = 16
		world.director.time = float(times[index])
		var clock := world.ctx.time
		var start := world.score.score
		world.step(GameWorld.DT)
		assert_not_null(tunnel.mode)
		if tunnel.mode == null:
			return
		var mode := tunnel.mode
		assert_not_null(mode.weapons)
		var origin_screen: Vector2 = mode.projector.project(mode.player_position).screen
		assert_gt(origin_screen.y, mode.reticle_screen_position().y + 50.0, "elevated camera exposes the shot path")
		for tick in 3000:
			if tunnel.mode == null:
				break
			world.step(GameWorld.DT)
		assert_true(mode.is_finished())
		assert_eq(mode.elapsed, 48.0)
		assert_eq(mode.player_position.x, 2.0)
		assert_gt(mode.player_position.y, 1.0)
		assert_eq(tunnel.route, "upper_reef")
		assert_gt(world.score.score, start)
		assert_lt(world.controller.shield_hp, 16)
		assert_eq(world.controller.shield_hp + world.lives, int(mode.current_health()))
		assert_eq(world.ctx.time, clock)
		assert_null(mode.finish())
		assert_true(mode.weapons.primitives.is_empty(), "return releases rail weapon presentation")
		assert_null(mode.weapons.world, "return releases suspended world reference")
		world.step(GameWorld.DT)
		assert_gt(world.ctx.time, clock)
		assert_null(tunnel.mode)
		rc.return_to_title()
		await get_tree().process_frame


func test_art_resolves_from_each_distinct_theme() -> void:
	for key: String in CampaignFlight.LEVELS.data:
		var flight := CampaignFlight.new(key, 123)
		var art := CampaignFlight.art_set(flight.theme.art)
		for sprite in ["tunnel_far", "tunnel_ring_a", "interceptor", "miniboss_idle", "fork_gate"]:
			assert_true(art.has_asset(sprite), key + " / " + sprite)
		assert_string_contains(art.lookup("tunnel_far").path, flight.theme.art)


func test_abort_restores_camera_and_hud_mid_transition() -> void:
	var main := preload("res://src/core/main.tscn").instantiate()
	add_child_autofree(main)
	var rc := main.get_node("RunController") as RunController
	var hud := main.get_node("UI/Hud") as Control
	rc.profile.read_only = true
	rc.autoplay = true
	rc.start_run(7)
	var world := rc.world
	var camera := world.camera_rig()
	var zoom := camera.base_zoom
	var offset := camera.base_offset
	world.director.time = world.tunnel.enter_at
	for tick in 23:
		world.step(GameWorld.DT)
	if not Settings.reduced_motion():
		assert_gt(camera.base_zoom, zoom)
		assert_gt(hud.scale.x, 1.0)
	rc.return_to_title()
	assert_null(world.tunnel.mode)
	assert_eq(camera.base_zoom, zoom)
	assert_eq(camera.base_offset, offset)
	assert_eq(hud.scale, Vector2.ONE)
	assert_eq(hud.modulate.a, 1.0)
	await get_tree().process_frame


func test_shields_then_lives_and_fatal_return() -> void:
	var world := GameWorld.new()
	add_child_autofree(world)
	world.setup_run(preload("res://data/power_bar/classic.tres"), RuleSet.new(), 3, Pilot.new())
	world.begin_sector(StageDef.new(), RuleSet.new(), SeededRng.new(1), 0)
	world.controller.shield_hp = 2
	world.return_from_tunnel({"score": 40, "health": {"current": 4}})
	assert_eq(world.controller.shield_hp, 1)
	assert_eq(world.lives, 3)
	world.return_from_tunnel({"score": 90, "health": {"current": 2}})
	assert_eq(world.lives, 2)
	assert_eq(world.stats.deaths, 1)
	world.return_from_tunnel({"score": 100, "health": {"current": 0}})
	assert_true(world.finished)
	assert_eq(world.score.score, 100)


func test_reticle_moves_first_and_crossing_enemies_fire() -> void:
	var mode := RearViewMode.new()
	add_child_autofree(mode)
	mode.flight = CampaignFlight.new(&"level_1", 7)
	mode.set_intent(Vector2.RIGHT)
	mode._tick_session(GameWorld.DT)
	assert_gt(mode.reticle_screen_position().x, 640.0)
	assert_eq(mode.player_position.x, 0.0)
	assert_eq(mode.rail_space.count, 2)
	mode._tick_session(GameWorld.DT)
	assert_gt(mode.player_position.x, 0.0)
	assert_lt(mode.player_position.x, mode.aim.x)
	for i in 106:
		mode._tick_session(GameWorld.DT)
	assert_has(mode.flight.sprites.values(), "shot_unreflectable")


func test_gate_opening_and_column_extents_match_rendered_shape() -> void:
	var at := Vector3(0, 0, 4)
	assert_false(RailActorRules.contact("obstacle_gate", at, 0.58, at, 0.32), "gate centre is open")
	assert_true(RailActorRules.contact("obstacle_gate", at, 0.58, at + Vector3(0.9, 0, 0), 0.32))
	assert_false(RailActorRules.contact("obstacle_gate", at, 0.58, at + Vector3(0, 0, 2), 0.32))
	assert_false(RailActorRules.contact("obstacle_gate", at, 0.58, at + Vector3(1.37, 1.37, 0), 0.32), "clear outer corner")
	assert_false(RailActorRules.contact("obstacle_gate", at, 0.58, at + Vector3(0.9, 0, 0.6), 0.32), "clear visible back face")
	assert_true(RailActorRules.contact("obstacle_pylon", at, 0.58, at + Vector3(0, 0.85, 0), 0.32))
	assert_false(RailActorRules.contact("obstacle_pylon", at, 0.58, at + Vector3(0.8, 0, 0), 0.32))


func test_drone_damage_destroys_once_and_windup_no_longer_fires() -> void:
	var mode := RearViewMode.new()
	add_child_autofree(mode)
	mode.flight = CampaignFlight.new(&"level_1", 7)
	mode._tick_session(GameWorld.DT)
	var id := mode.flight._attack_id
	assert_true(mode.flight.damage_target(mode, id, 0.5))
	assert_gt(float(mode.flight.target_hp[id]), 0.0)
	assert_true(mode.flight.damage_target(mode, id, 50.0))
	assert_false(mode.flight.damage_target(mode, id, 50.0))
	assert_eq(mode.flight.kills, 1)
	assert_eq(mode.current_score(), 100)
	for tick in 107:
		mode._tick_session(GameWorld.DT)
	assert_does_not_have(mode.flight.sprites.values(), "shot_unreflectable")


func test_campaign_exit_cancels_held_beam_before_done() -> void:
	var main := preload("res://src/core/main.tscn").instantiate()
	add_child_autofree(main)
	var rc := main.get_node("RunController") as RunController
	rc.profile.read_only = true
	rc.tutorial_pending = false
	rc._start_level = &"level_1"
	rc.start_run(7)
	var world := rc.world
	world.set_intent_source(Pilot.new())
	world.ctx.rules.values["shot_weapon"] = "laser"
	world.controller.receiver.bar.levels[&"laser"] = 0
	world.controller.receiver.bar.levels[&"double"] = 0
	world.director.time = world.tunnel.enter_at
	for i in 60:
		world.step(GameWorld.DT)
	var mode := world.tunnel.mode
	assert_eq(mode.weapons.main.id, &"laser")
	assert_true(mode.weapons.primitives.any(func(p: Dictionary) -> bool: return p.continuous))
	mode.duration = mode.elapsed + GameWorld.DT
	world.step(GameWorld.DT)
	assert_eq(mode.transition.phase, RearTransition.Phase.EXIT)
	assert_false(mode.weapons.primitives.any(func(p: Dictionary) -> bool: return p.continuous))
	assert_true(mode.weapons.charges.live.is_empty())
	assert_false(mode.is_finished(), "held effects stop before the exit fade finishes")
