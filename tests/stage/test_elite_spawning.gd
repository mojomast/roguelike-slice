extends GutTest
## Elites rolled by the StageDirector reach the field: boosted HP, a gold
## aura, an elite_spawned announcement, and an Essence Orb when they die.

const STAGE := preload("res://data/stages/stage_1.tres")
const LAYOUT := preload("res://data/power_bar/classic.tres")
const SPINNER := preload("res://data/enemies/spinner.tres")
const RANK := 4.0

var world: GameWorld


func before_each() -> void:
	world = GameWorld.new()
	add_child(world)
	world.set_physics_process(false)
	var run := RunState.new(1)
	world.setup_run(LAYOUT, run.rules(), run.start_lives(), null)
	world.begin_sector(STAGE, run.rules(), run.sector_rng(), 0)


func after_each() -> void:
	world.free()
	world = null


func _orbs() -> Array[EssenceOrb]:
	var out: Array[EssenceOrb] = []
	for c in world.pickups.live:
		if c is EssenceOrb:
			out.append(c as EssenceOrb)
	return out


func test_an_elite_flagged_entry_spawns_an_elite() -> void:
	var seed_value := -1
	var schedule: Array[Dictionary] = []
	for s in range(1, 40):
		schedule = StageDirector.build_schedule(STAGE, SeededRng.new(s), RANK)
		if schedule.any(func(e: Dictionary) -> bool: return bool(e.get("elite", false))):
			seed_value = s
			break
	assert_gt(seed_value, 0, "some seed rolls an elite at rank %s" % RANK)
	var expected := 0
	for entry in schedule:
		if bool(entry.get("elite", false)):
			expected += 1
	var d := StageDirector.new()
	d.spawn_requested.connect(world._spawn_enemy)
	d.elite_spawn_requested.connect(world._spawn_elite)
	watch_signals(EventBus)
	d.start(STAGE, SeededRng.new(seed_value), RANK)
	var elites: Array[Entity] = []
	for i in int(STAGE.duration * 60.0) + 120:
		d.tick(GameWorld.DT, 1)
		for e in world.ctx.enemies:
			if EnemyFactory.is_elite(e) and not elites.has(e):
				elites.append(e)
	assert_eq(elites.size(), expected, "every elite-flagged entry spawned an elite")
	assert_eq(get_signal_emit_count(EventBus, "elite_spawned"), expected)
	assert_lt(elites.size(), world.ctx.enemies.size(), "ordinary spawns stay ordinary")
	for e in elites:
		var def := e.def as EnemyDef
		assert_almost_eq(e.health().max_hp, def.hp * EnemyFactory.ELITE_HP_MULT, 0.001, "%s has elite HP" % def.id)


func test_plain_and_elite_spawn_signals_spawn_the_right_kind() -> void:
	watch_signals(EventBus)
	world.director.spawn_requested.emit(SPINNER, Vector2(900, 300), false, -1, false)
	var e: Entity = world.ctx.enemies[-1]
	assert_false(EnemyFactory.is_elite(e))
	assert_almost_eq(e.health().max_hp, SPINNER.hp, 0.001)
	assert_signal_not_emitted(EventBus, "elite_spawned")
	world.director.elite_spawn_requested.emit(SPINNER, Vector2(900, 300), false, -1, false)
	var elite: Entity = world.ctx.enemies[-1]
	assert_true(EnemyFactory.is_elite(elite))
	assert_signal_emitted_with_parameters(EventBus, "elite_spawned", [Vector2(900, 300)])


func test_elite_death_drops_an_essence_orb() -> void:
	world._spawn_enemy(SPINNER, Vector2(700, 300), false, -1, false, true)
	var elite: Entity = world.ctx.enemies[-1]
	var hb := elite.get_component(Hitbox) as Hitbox
	world._on_damage(hb, 9999.0, elite.global_position)
	assert_true(elite.dead)
	var orbs := _orbs()
	assert_eq(orbs.size(), 1, "an elite always drops exactly one orb")
	var present := world.controller.weapons.fusion.essences()
	assert_ne(orbs[0].essence_id, &"")
	assert_false(present.has(orbs[0].essence_id), "the orb carries an essence the core lacks")


func test_ordinary_death_drops_no_orb() -> void:
	world._spawn_enemy(SPINNER, Vector2(700, 300), false, -1, false)
	var e: Entity = world.ctx.enemies[-1]
	world._on_damage(e.get_component(Hitbox) as Hitbox, 9999.0, e.global_position)
	assert_eq(_orbs().size(), 0)


func test_orb_choice_is_seeded_per_run() -> void:
	var picks: Array[StringName] = []
	for round_i in 2:
		var w := GameWorld.new()
		add_child(w)
		w.set_physics_process(false)
		var run := RunState.new(9)
		w.setup_run(LAYOUT, run.rules(), run.start_lives(), null)
		w.begin_sector(STAGE, run.rules(), run.sector_rng(), 0)
		w._spawn_enemy(SPINNER, Vector2(700, 300), false, -1, false, true)
		var e: Entity = w.ctx.enemies[-1]
		w._on_damage(e.get_component(Hitbox) as Hitbox, 9999.0, e.global_position)
		for c in w.pickups.live:
			if c is EssenceOrb:
				picks.append((c as EssenceOrb).essence_id)
		w.free()
	assert_eq(picks.size(), 2)
	assert_eq(picks[0], picks[1], "the same seed drops the same essence")
