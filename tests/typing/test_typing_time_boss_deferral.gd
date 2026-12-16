extends GutTest

var _enabled: bool


func before_each() -> void:
	_enabled = Settings.instance().typing_segments_enabled
	Settings.instance().typing_segments_enabled = true


func after_each() -> void:
	Settings.instance().typing_segments_enabled = _enabled


func test_due_time_segment_waits_for_either_live_boss_without_consuming_the_entry() -> void:
	for mid in [false, true]:
		var world := add_child_autofree(GameWorld.new()) as GameWorld
		world.set_physics_process(false)
		var rules := RuleSet.new()
		world.setup_run(load("res://data/power_bar/classic.tres"), rules, 3, Autopilot.new())
		var stage := StageDef.new()
		stage.id = &"typing_deferral"
		stage.duration = 120.0
		stage.scroll_speed = 0.0
		var segment: TypingSegmentDef = load("res://data/typing/segments/l1_time.tres")
		stage.typing_segments = [segment] as Array[TypingSegmentDef]
		world.begin_sector(stage, rules, SeededRng.new(2), 0)
		world.step(GameWorld.DT)
		var boss_def: BossDef = load("res://data/bosses/gatekeeper.tres")
		if mid:
			world._spawn_mid_boss(boss_def)
		else:
			world._spawn_boss(boss_def)
		var boss := world.mid_boss if mid else world.boss
		world.typing._stage_clock = segment.at_time
		var pending := world.typing._next_segment
		world.step(GameWorld.DT)
		assert_false(world.typing.is_active(), "A timed segment cannot dock under live boss fire")
		assert_true(world.controller.intent_source is Autopilot, "The pilot retains movement")
		assert_eq(world.typing._next_segment, pending, "The due segment stays queued")
		boss.despawn()
		world.step(GameWorld.DT)
		assert_true(world.typing.is_active())
		assert_eq(world.typing.segment_id(), segment.id)
		assert_eq(world.typing._next_segment, pending + 1, "The pending entry starts exactly once")
