extends GutTest
## Real-run wiring: GameWorld turns drive_behaviors on, so a stage spawn
## reaches each behaviour and the generated volleys. Bare fixtures stay off.


const STAGE := preload("res://data/stages/stage_2.tres")
const LAYOUT := preload("res://data/power_bar/classic.tres")
const LANCER := preload("res://data/enemies/lancer.tres")
const SNIPER := preload("res://data/enemies/sniper.tres")
const SWARMLING := preload("res://data/enemies/swarmling.tres")
const BOMBER := preload("res://data/enemies/bomber.tres")
const SHIELD := preload("res://data/enemies/shieldbearer.tres")
const PULSAR := preload("res://data/enemies/pulsar.tres")
const HORNET := preload("res://data/enemies/hornet.tres")
const ORBITER := preload("res://data/enemies/orbiter.tres")
const SENTINEL := preload("res://data/enemies/sentinel.tres")
const CRAYON := preload("res://data/enemies/crayon_sprinter.tres")
const WASP := preload("res://data/enemies/chrome_wasp.tres")
const DT := GameWorld.DT


func _world() -> GameWorld:
	var world := GameWorld.new()
	add_child_autofree(world)
	world.set_physics_process(false)
	var rules := RuleSet.new()
	world.setup_run(LAYOUT, rules, 99, null)
	world.difficulty.configure(false, true)
	# Typing segments pause the director. This run plays the wave timeline
	# straight through so the hatch and walker spawns are the stage's own.
	var stage: StageDef = STAGE.duplicate(true)
	var no_typing: Array[TypingSegmentDef] = []
	stage.typing_segments = no_typing
	world.begin_sector(stage, rules, SeededRng.new(3), 0)
	return world


func _step(world: GameWorld, seconds: float) -> void:
	var n := int(seconds / DT)
	for i in n:
		world.step(DT)


func _driver(world: GameWorld, id: StringName) -> BehaviorDriver:
	for e in world.ctx.enemies:
		var driver := e.get_node_or_null("Behavior") as BehaviorDriver
		if driver != null and driver.behavior_id == id and not driver.retired:
			return driver
	return null


func test_stage_spawn_reaches_walker_and_hatch() -> void:
	var world := _world()
	var walked := false
	var opened := false
	var hatch_seen := 0
	var walker_x := {}
	for i in int(24.0 / DT):
		world.step(DT)
		for e in world.ctx.enemies:
			if e.entity_id == &"hatch":
				hatch_seen += 1
			var feet := e.get_component(GroundWalker) as GroundWalker
			if feet != null:
				if not walker_x.has(e.serial):
					walker_x[e.serial] = e.position.x
				elif absf(e.position.x - float(walker_x[e.serial])) > 8.0:
					walked = true
			var gate := e.get_component(HatchGate) as HatchGate
			if gate != null and gate.is_open:
				opened = true
	assert_true(walked, "a stage walker moves on its GroundWalker")
	assert_true(opened, "a stage hatch opens its HatchGate (samples %d)" % hatch_seen)


func test_spawned_enemies_run_their_behaviours() -> void:
	var world := _world()
	world._spawn_enemy(LANCER, Vector2(1100, 360), false, -1, false)
	world._spawn_enemy(SNIPER, Vector2(1200, 280), false, -1, false)
	world._spawn_enemy(BOMBER, Vector2(1000, 200), false, -1, false)
	world._spawn_enemy(SHIELD, Vector2(900, 400), false, -1, false)
	for i in 5:
		world._spawn_enemy(SWARMLING, Vector2(1100, 240 + i * 28), false, -1, false)
	var sniper := _driver(world, &"strafe")
	var sniper_y: float = sniper.get_parent().position.y
	_step(world, 0.35)
	assert_gt(_driver(world, &"charge").steps, 0, "the lancer charges")
	assert_gt(absf(_driver(world, &"strafe").get_parent().position.y - sniper_y), 4.0,
		"the sniper strafes off its lane centre")
	assert_gt(_driver(world, &"curve_dive").steps, 0, "the bomber dives")
	assert_gt(_driver(world, &"flock").steps, 0, "the swarm flocks")
	var shield := _driver(world, &"regroup")
	assert_gt(shield.steps, 0, "the shieldbearer regroups")
	var shield_body := shield.get_parent() as Entity
	var home_x := shield_body.position.x
	shield_body.health().hp = shield_body.health().max_hp * 0.4
	_step(world, 0.4)
	assert_gt(shield_body.position.x, home_x + 10.0, "a hurt shieldbearer retreats")
	_step(world, 1.2)
	var lancer := _driver(world, &"charge")
	assert_true(lancer == null or lancer.retired or lancer.get_parent().position.x < 900.0,
		"the lancer dash closes on the player")


func test_generated_patterns_replace_the_live_volley() -> void:
	var world := _world()
	world._spawn_enemy(PULSAR, Vector2(1000, 300), false, -1, false)
	world._spawn_enemy(HORNET, Vector2(1000, 340), false, -1, false)
	world._spawn_enemy(WASP, Vector2(1000, 380), false, -1, false)
	world._spawn_enemy(ORBITER, Vector2(1000, 420), false, -1, false)
	world._spawn_enemy(SENTINEL, Vector2(1000, 460), false, -1, false)
	world._spawn_enemy(CRAYON, Vector2(900, 240), false, -1, false)
	_step(world, 0.1)
	assert_eq(_emitter_generator(world, &"pulsar"), &"rose")
	assert_eq(_emitter_generator(world, &"hornet"), &"spiral")
	assert_eq(_emitter_generator(world, &"chrome_wasp"), &"sine_column")
	assert_eq(_emitter_generator(world, &"orbiter"), &"fan_with_gap")
	assert_eq(_emitter_generator(world, &"sentinel"), &"lissajous")
	var before := world.bullets.spawned_total
	var fires := 0
	for i in int(2.6 / DT):
		world.step(DT)
		var crayon := _driver(world, &"sniper_orbit")
		if crayon != null:
			fires = maxi(fires, crayon.fires)
	assert_gt(fires, 0, "the crayon sprinter fires from its orbit")
	assert_gt(world.bullets.spawned_total, before, "the orbit volley reaches the bullet field")


func _emitter_generator(world: GameWorld, id: StringName) -> StringName:
	for e in world.ctx.enemies:
		if e.entity_id != id:
			continue
		var emitter := e.get_component(Emitter) as Emitter
		if emitter != null and not emitter.patterns.is_empty():
			return emitter.patterns[0].generator
	return &""
