extends GutTest

const DOCK := TypingView.CENTER
const LAYOUT := preload("res://data/power_bar/classic.tres")


func test_long_approaches_are_visible_and_deflect_range_is_exact() -> void:
	for i in 32:
		var direction := Vector2.from_angle(TAU * i / 32.0)
		for distance in [28.0, 100.0, GlyphShotField.DEFLECT_RADIUS]:
			var shot: Vector2 = DOCK + direction * distance
			assert_true(TypingFlight.project(shot).is_equal_approx(shot))
		var far := DOCK + direction * 850.0
		var delta := TypingFlight.project(far) - DOCK
		assert_gt(delta.length(), GlyphShotField.DEFLECT_RADIUS)
		assert_lte(absf(delta.x), 393.01)
		assert_lte(absf(delta.y), 183.01)


func test_ship_tracks_hits_without_moving_the_damage_dock() -> void:
	var flight: TypingFlight = add_child_autofree(TypingFlight.new())
	var ship: SkinnedSprite = add_child_autofree(SkinnedSprite.new())
	var target: TypingCarrier = add_child_autofree(TypingCarrier.new())
	target.position = DOCK + Vector2.UP * 300
	flight.fire(target.position, true)
	flight.follow(GameWorld.DT, ship, target, true, false, false)
	assert_lt(ship.rotation, 0.0)
	assert_lt(flight.pan.y, 0.0)
	assert_gt(ship.position.y, 0.0)
	assert_gt(flight.burst_left, 0.0)
	flight.follow(GameWorld.DT, ship, target, true, false, true)
	assert_eq(flight.pan, Vector2.ZERO)
	assert_eq(ship.rotation, 0.0)
	assert_eq(ship.position, Vector2.ZERO)
	flight.reset()
	assert_false(flight.visible)
	assert_eq(flight.shot_left, 0.0)


func test_wave_formation_fans_out_at_equal_flight_distance() -> void:
	var director: TypingDirector = add_child_autofree(TypingDirector.new())
	director._segment = TypingSegmentDef.new()
	for i in TypingSegmentDef.MAX_LIVE_WORDS:
		var next := director._wave_spawn_position(DOCK + Vector2.RIGHT * 700)
		assert_almost_eq(DOCK.distance_to(next), TypingDirector.SPAWN_RADIUS_X, 0.01)
		for carrier in director.carriers:
			var gap := TypingFlight.project(next).distance_to(TypingFlight.project(carrier.position))
			assert_gt(gap, 120.0)
		var target: TypingCarrier = add_child_autofree(TypingCarrier.new())
		target.position = next
		director.carriers.append(target)


func test_rear_elite_loot_starts_at_the_visible_kill_instead_of_beyond_the_cull_plane() -> void:
	var world: GameWorld = add_child_autofree(GameWorld.new())
	world.set_physics_process(false)
	var rules := RuleSet.new()
	world.setup_run(LAYOUT, rules, 3, TypingDirector.NeutralIntent.new())
	world.begin_sector(StageDef.new(), rules, SeededRng.new(7), 0)
	world.step(GameWorld.DT)
	var director := world.typing
	director._begin_segment(load("res://data/typing/segments/l1_time.tres"))
	assert_true(director._spawn_wave_carrier({
		"enemy": preload("res://data/enemies/dart.tres"), "at": Vector2(-60, 360), "elite": true
	}))
	var target := director.carriers[0]
	assert_lt(target.position.x, -40.0)
	var at := TypingFlight.project(target.position)
	for key in target.word:
		director._feed_token(key)
	assert_gt(world.pickups.live.size(), 0)
	for drop in world.pickups.live:
		assert_true(drop.position.is_equal_approx(at))
	director._finish_segment()


func test_live_target_input_feedback_and_exit() -> void:
	var hud: Hud = add_child_autofree(Hud.new())
	var world: GameWorld = add_child_autofree(GameWorld.new())
	world.set_physics_process(false)
	var rules := RuleSet.new()
	world.setup_run(LAYOUT, rules, 3, TypingDirector.NeutralIntent.new())
	var stage := StageDef.new()
	world.begin_sector(stage, rules, SeededRng.new(71), 0)
	var director := world.typing
	world.step(GameWorld.DT)
	director._begin_segment(load("res://data/typing/segments/l1_time.tres"))
	assert_false(hud.kill_feed.visible)
	assert_false(world.controller.options.visible)
	for i in 180:
		world.step(GameWorld.DT)
		if not director.carriers.is_empty():
			break
	assert_false(director.carriers.is_empty())
	if director.carriers.is_empty():
		return
	var carrier := director.carriers[0]
	var engine := director.engine()
	assert_eq(director.ticker.focus_id, carrier.target_id)
	director._feed_token(carrier.word.left(1))
	assert_gt(director.flight.shot_left, 0.0)
	assert_eq(director.ticker.locked_progress(), 1)
	var letter := "x" if engine.next_expected() != "x" else "y"
	director.glyph_shots.spawn(letter, DOCK + Vector2.LEFT * 100, DOCK, 20)
	world.step(GameWorld.DT)
	assert_eq(director.ticker.deflect_key, letter)
	director._feed_token(letter)
	assert_gt(director.flight.deflect_left, 0.0)
	assert_eq(engine.mistakes_total, 0)
	director._feed_token(letter)
	assert_gt(director.flight.error_left, 0.0)
	director.set_modal_open(true)
	assert_false(director.flight.visible)
	director._finish_segment()
	assert_true(hud.kill_feed.visible)
	assert_true(world.controller.options.visible)
	assert_eq(world.controller.sprite.position, Vector2.ZERO)
	assert_eq(world.controller.sprite.rotation, 0.0)
	assert_eq(director.view.lead, Vector2.ZERO)


func test_closing_boss_word_keeps_its_shot_until_the_burst_ends() -> void:
	var settings := Settings.instance()
	var old_segments := settings.typing_segments_enabled
	settings.typing_segments_enabled = true
	var source: TypingSegmentDef = load("res://data/typing/segments/l1_mid_boss.tres")
	var segment := source.duplicate(true) as TypingSegmentDef
	segment.phase = source.phase.duplicate(true) as TypingPhaseDef
	segment.phase.words_per_phase = 1
	var stage := StageDef.new()
	stage.typing_segments = [segment] as Array[TypingSegmentDef]
	var world: GameWorld = add_child_autofree(GameWorld.new())
	world.set_physics_process(false)
	world.setup_run(LAYOUT, RuleSet.new(), 3, TypingDirector.NeutralIntent.new())
	world.begin_sector(stage, RuleSet.new(), SeededRng.new(11), 0)
	world._spawn_mid_boss(load("res://data/bosses/gatekeeper.tres"))
	for _i in 90:
		world.step(GameWorld.DT)
	var boss := world.mid_boss
	var health := boss.health()
	var chip := boss.get_node_or_null(^"CoreHitbox") as Hitbox
	world._on_damage(chip, health.hp - health.max_hp * 0.60, boss.global_position)
	var started := false
	for _i in 180:
		world.step(GameWorld.DT)
		if world.typing.segment_id() == segment.id and not world.typing.carriers.is_empty():
			started = true
			break
	assert_true(started, "the one-word boss phase puts a carrier on screen")
	if not started:
		settings.typing_segments_enabled = old_segments
		return
	var engine := world.typing.engine()
	var target_id := int(engine.targets()[0])
	var word := engine.remaining(target_id)
	for i in word.length() - 1:
		engine.feed(word.substr(i, 1))
	for _i in 12:
		world.step(GameWorld.DT)
	assert_eq(world.typing.flight.burst_left, 0.0)
	engine.feed(word.substr(word.length() - 1, 1))
	assert_true(world.typing._boss_phase.done(), "that letter is the one that clears the phase")
	var closed := false
	for _i in 30:
		world.step(GameWorld.DT)
		if not world.typing.is_active():
			closed = true
			break
	assert_true(closed, "the phase tears down once the closing word lands")
	assert_gt(world.typing.flight.burst_left, 0.0, "the impact ring outlives the teardown")
	assert_true(world.typing.flight.visible)
	assert_eq(world.controller.sprite.position, Vector2.ZERO)
	var faded := false
	for _i in int(ceil(TypingFlight.BURST_TIME / GameWorld.DT)) + 8:
		world.step(GameWorld.DT)
		if world.typing.flight.burst_left <= 0.0 and not world.typing.flight.visible:
			faded = true
			break
	assert_true(faded, "the burst hides itself when the timer ends")
	settings.typing_segments_enabled = old_segments
