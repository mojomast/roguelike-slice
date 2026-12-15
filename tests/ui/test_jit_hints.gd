extends GutTest
## LIVE-TRAINING: field hints fire once, and the slow-mo beat stays off for bots.


func test_new_hints_fire_once_with_live_glyphs() -> void:
	var hints := HintScheduler.new()
	var first := hints.notify("first_crowd", 1.0)
	assert_eq(String(first.get("id", "")), "dash")
	assert_string_contains(InputGlyphs.format(String(first.get("text", ""))), "C")
	var again := hints.notify("first_crowd", 20.0)
	assert_true(again.is_empty())
	var bomb := hints.notify("first_swarm", 20.0)
	assert_eq(String(bomb.get("id", "")), "bomb")
	assert_string_contains(InputGlyphs.format(String(bomb.get("text", ""))), "V")


func test_scanner_reports_crowd_swarm_and_wing() -> void:
	var world := GameWorld.new()
	add_child(world)
	world.set_physics_process(false)
	var run := RunState.new(1)
	world.setup_run(preload("res://data/power_bar/classic.tres"), run.rules(), run.start_lives(), null)
	world.begin_sector(preload("res://data/stages/stage_1.tres"), run.rules(), run.sector_rng(), 0)
	world.running = true
	var pool: BulletPool = world.bullets.pools[BulletField.Team.ENEMY]
	var round := preload("res://data/bullets/enemy_round.tres") as BulletDef
	for i in JitHints.SWARM_SHOTS:
		var at := world.player.position + Vector2(20.0, float(i))
		world.bullets.spawn(round, at, Vector2.LEFT, BulletField.Team.ENEMY)
	assert_true(JitHints.scan(world).has("first_crowd"))
	assert_true(JitHints.scan(world).has("first_swarm"))
	for i in JitHints.WING_ENEMIES:
		world.spawn_extra(preload("res://data/enemies/dart.tres"), world.player.position + Vector2(80, float(i) * 20.0))
	assert_true(JitHints.scan(world).has("first_wing"))
	assert_gt(pool.count, 0)
	world.free()


func test_beat_is_off_headless_and_for_bots() -> void:
	var jit := JitHints.new()
	assert_false(jit.beat_allowed(true, false, false))
	assert_false(jit.beat_allowed(false, true, false))
	assert_false(jit.beat_allowed(false, false, true))
	assert_false(jit.beat_allowed(false, false, false))
	jit.beat_in_headless = true
	assert_true(jit.beat_allowed(false, false, false))
	jit.start_beat()
	assert_almost_eq(jit.scale(), JitHints.BEAT_SCALE, 0.001)
	assert_true(jit.tick(JitHints.BEAT_S))
	assert_almost_eq(jit.scale(), 1.0, 0.001)
