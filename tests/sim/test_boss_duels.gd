extends GutTest

const LEVELS: Array[LevelDef] = [
	preload("res://data/levels/level_1.tres"),
	preload("res://data/levels/level_2.tres"),
	preload("res://data/levels/level_3.tres"),
	preload("res://data/levels/level_4.tres"),
	preload("res://data/levels/level_5.tres"),
]
const DUELS: Dictionary = {
	&"clot_colossus": preload("res://data/bosses/clot_colossus.tres"),
	&"core_warden": preload("res://data/bosses/core_warden.tres"),
	&"dreadnought": preload("res://data/bosses/dreadnought.tres"),
	&"forge_core": preload("res://data/bosses/forge_core.tres"),
	&"gatekeeper": preload("res://data/bosses/gatekeeper.tres"),
	&"heart_of_the_vein": preload("res://data/bosses/heart_of_the_vein.tres"),
	&"hive_guardian": preload("res://data/bosses/hive_guardian.tres"),
	&"ink_tyrant": preload("res://data/bosses/ink_tyrant.tres"),
	&"windup_giant": preload("res://data/bosses/windup_giant.tres"),
}
const LAYOUT: PowerBarDef = preload("res://data/power_bar/classic.tres")
const RUN_SEED := 5
const MID_RUN_SECTOR := 2
const MAX_LOST_LIVES := 2
const MID_RUN_POWER_SLOTS: Array[StringName] = [
	&"speed", &"speed", &"missile", &"laser", &"option", &"option",
]
const BUDGET_BASE_TICKS := 60 * 15
const BUDGET_TICKS_PER_HP := 3
const BUDGET_TICKS_PER_PHASE := 60 * 8
const MAX_DUEL_TICKS := int((GameWorld.BOSS_TIME_LIMIT + GameWorld.BOSS_CLEAR_DELAY + 1.0) * 60.0)


func _tick_budget(def: BossDef) -> int:
	return BUDGET_BASE_TICKS + ceili(def.hp) * BUDGET_TICKS_PER_HP + def.phases.size() * BUDGET_TICKS_PER_PHASE


func _mid_run_loadout(run: RunState) -> Array[StringName]:
	var registry := UpgradeRegistry.load_dir()
	var picks: Array[StringName] = []
	while run.sector < MID_RUN_SECTOR:
		var offer := run.roll_draft(registry)
		var pick := RunController.autoplay_pick(offer)
		if pick != null:
			run.add_upgrade(pick)
			picks.append(pick.id)
		run.advance()
	return picks


func _apply_mid_run_power(world: GameWorld) -> void:
	var receiver := world.controller.receiver
	for slot in MID_RUN_POWER_SLOTS:
		for _step in LAYOUT.slots.size() + 1:
			if receiver.bar.highlighted() == slot:
				break
			receiver.collect()
		receiver.activate(world.player.global_position)


func _play_duel(def: BossDef) -> Dictionary:
	var run := RunState.new(RUN_SEED)
	var picks := _mid_run_loadout(run)
	var world := GameWorld.new()
	add_child(world)
	world.set_physics_process(false)
	world.setup_run(LAYOUT, run.rules(), run.start_lives(), Autopilot.new())
	_apply_mid_run_power(world)
	var stage := StageDef.new()
	stage.id = &"boss_duel"
	stage.display_name = "Boss Duel"
	stage.duration = GameWorld.BOSS_TIME_LIMIT * 2.0
	stage.scroll_speed = 0.0
	world.begin_sector(stage, run.rules(), run.sector_rng(), run.sector)
	var defeat_ticks: Array[int] = []
	var escapes: Array[String] = []
	var outcome: Array = [null]
	var on_defeat := func(boss_name: String, _at: Vector2) -> void:
		if boss_name == def.display_name:
			defeat_ticks.append(world.tick_count)
	var on_escape := func(boss_name: String) -> void:
		if boss_name == def.display_name:
			escapes.append(boss_name)
	EventBus.boss_defeated.connect(on_defeat)
	EventBus.boss_escaped.connect(on_escape)
	world.sector_finished.connect(func(won: bool) -> void: outcome[0] = won)
	world._spawn_boss(def)
	for _tick in MAX_DUEL_TICKS:
		world.step(GameWorld.DT)
		if outcome[0] != null:
			break
	EventBus.boss_defeated.disconnect(on_defeat)
	EventBus.boss_escaped.disconnect(on_escape)
	var boss_hp := -1.0
	var phase := -1
	var mode := -1
	if is_instance_valid(world.boss):
		if world.boss.health() != null:
			boss_hp = world.boss.health().hp
		var brain := world.boss.get_component(BossBrain) as BossBrain
		if brain != null:
			phase = brain.phase_index
			mode = brain.mode
	var result := {
		"boss": String(def.id),
		"seed": RUN_SEED,
		"ticks": world.tick_count,
		"defeat_tick": defeat_ticks[0] if not defeat_ticks.is_empty() else -1,
		"budget": _tick_budget(def),
		"outcome": outcome[0],
		"lives": world.lives,
		"deaths": int(world.stats.deaths),
		"escaped": escapes,
		"boss_hp": boss_hp,
		"phase": phase,
		"mode": mode,
		"picks": picks,
	}
	world.free()
	print("BOSS-DUEL %s" % _describe(result))
	return result


func _describe(result: Dictionary) -> String:
	return "boss=%s seed=%d ticks=%d defeat_tick=%d budget=%d outcome=%s lives=%d deaths=%d escaped=%s boss_hp=%.3f phase=%d mode=%d picks=%s" % [
		String(result.boss), int(result.seed), int(result.ticks), int(result.defeat_tick),
		int(result.budget), str(result.outcome), int(result.lives), int(result.deaths),
		str(result.escaped), float(result.boss_hp), int(result.phase), int(result.mode), str(result.picks)]


func _check_duel(id: StringName) -> void:
	var def := DUELS[id] as BossDef
	var result := _play_duel(def)
	var details := _describe(result)
	assert_gt(int(result.defeat_tick), 0, "the boss was defeated: %s" % details)
	assert_lt(int(result.defeat_tick), int(result.budget), "defeat fits the HP/phase budget: %s" % details)
	assert_lt(int(result.defeat_tick), int(GameWorld.BOSS_TIME_LIMIT * 60.0),
		"defeat precedes the world boss time limit: %s" % details)
	assert_true((result.escaped as Array).is_empty(), "the boss did not escape: %s" % details)
	assert_eq(result.outcome, true, "the duel ended in a win: %s" % details)
	assert_lte(int(result.deaths), MAX_LOST_LIVES, "the player lost at most two lives: %s" % details)


func _level_boss_ids() -> Array[StringName]:
	var ids: Array[StringName] = []
	for level in LEVELS:
		var candidates: Array[BossDef] = [level.stage.boss, level.stage.mid_boss]
		candidates.append_array(level.stage.extra_mid_bosses)
		for def in candidates:
			if def != null and not ids.has(def.id):
				ids.append(def.id)
	ids.sort()
	return ids


func test_every_level_boss_has_a_duel_test() -> void:
	var expected := _level_boss_ids()
	var covered: Array[StringName] = []
	for id in DUELS:
		covered.append(id)
	covered.sort()
	assert_false(expected.is_empty(), "level data supplies bosses to cover")
	assert_eq(covered, expected)


func test_clot_colossus_is_defeated_in_a_duel() -> void:
	_check_duel(&"clot_colossus")


func test_core_warden_is_defeated_in_a_duel() -> void:
	_check_duel(&"core_warden")


func test_dreadnought_is_defeated_in_a_duel() -> void:
	_check_duel(&"dreadnought")


func test_forge_core_is_defeated_in_a_duel() -> void:
	_check_duel(&"forge_core")


func test_gatekeeper_is_defeated_in_a_duel() -> void:
	_check_duel(&"gatekeeper")


func test_heart_of_the_vein_is_defeated_in_a_duel() -> void:
	_check_duel(&"heart_of_the_vein")


func test_hive_guardian_is_defeated_in_a_duel() -> void:
	_check_duel(&"hive_guardian")


func test_ink_tyrant_is_defeated_in_a_duel() -> void:
	_check_duel(&"ink_tyrant")


func test_windup_giant_is_defeated_in_a_duel() -> void:
	_check_duel(&"windup_giant")
