extends GutTest
## TST-12 smoke guard: every shipped sector modifier and upgrade can enter
## the real run-flow rule path and survive a short headless level 1 autopilot
## slice without corrupting lives, score or hit points.

const LEVEL: LevelDef = preload("res://data/levels/level_1.tres")
const LAYOUT: PowerBarDef = preload("res://data/power_bar/classic.tres")

const RUN_SEED := 0
const SMOKE_SECONDS := 20
const SMOKE_TICKS := 60 * SMOKE_SECONDS

var _settings: Settings
var _old_typing_segments := false


func before_each() -> void:
	_settings = Settings.instance()
	_old_typing_segments = _settings.typing_segments_enabled
	# This guard exercises the shooter rules, not the typing-mode director.
	# Pinning the setting also keeps the slice independent of local user config.
	_settings.typing_segments_enabled = false


func after_each() -> void:
	_settings.typing_segments_enabled = _old_typing_segments


func test_every_modifier_survives_a_short_autopilot_run() -> void:
	var registry := UpgradeRegistry.load_dir()
	var modifiers := ModifierDef.load_all()
	assert_gt(modifiers.size(), 0, "data/modifiers ships at least one modifier")
	var failures: Array[String] = []
	for modifier in modifiers:
		var result := _play_modifier_run(registry, modifier)
		_append_result_failures(String(modifier.id), result, failures)
	assert_true(failures.is_empty(), "\n".join(failures))


func test_every_upgrade_can_be_applied_and_a_short_run_completes() -> void:
	var registry := UpgradeRegistry.load_dir()
	var upgrades := registry.all()
	assert_gt(upgrades.size(), 0, "data/upgrades ships at least one upgrade")
	var failures: Array[String] = []
	for upgrade in upgrades:
		var result := _play_upgrade_run(registry, upgrade)
		_append_result_failures(String(upgrade.id), result, failures)
	assert_true(failures.is_empty(), "\n".join(failures))


func _new_run(registry: UpgradeRegistry) -> RunState:
	var options := RunOptions.new()
	return RunFlowHelpers.create_run(RUN_SEED, LEVEL.id, RunState.DEFAULT_DECK_ID,
		options.effective_pressure(), options.is_daily(), "", registry)


func _make_world(run: RunState) -> GameWorld:
	var world := GameWorld.new()
	add_child(world)
	world.set_physics_process(false)
	world.setup_run(LAYOUT, run.rules(), run.start_lives(), Autopilot.new())
	return world


func _play_modifier_run(registry: UpgradeRegistry, modifier: ModifierDef) -> Dictionary:
	var run := _new_run(registry)
	# Run start rolls route modifiers through the data-driven map assignment.
	# The smoke target itself is then patched with the same rules helper the
	# controller uses when a modified route is chosen.
	ModifierDef.assign_to_map(run.sector_map, run.run_seed)
	var world := _make_world(run)
	var sector_rules := RunController.rules_with_modifier(run.rules(), modifier)
	return _play_slice(world, run, sector_rules)


func _play_upgrade_run(registry: UpgradeRegistry, upgrade: UpgradeDef) -> Dictionary:
	var run := _new_run(registry)
	var world := _make_world(run)
	var offer: Array[UpgradeDef] = [upgrade]
	var gained := RunFlowHelpers.apply_upgrade_choice(run, offer, upgrade.id)
	world.lives += gained
	return _play_slice(world, run, run.rules())


func _play_slice(world: GameWorld, run: RunState, rules: RuleSet) -> Dictionary:
	world.begin_sector(LEVEL.stage, rules, run.sector_rng(), run.sector_rank(), LEVEL.track)
	var saw_enemy := false
	for i in SMOKE_TICKS:
		world.step(GameWorld.DT)
		if not saw_enemy and not world.ctx.enemies.is_empty():
			saw_enemy = true
	var result := {
		"lives": world.lives,
		"score": world.score.score,
		"hp": world.controller.health.hp,
		"shield_hp": world.controller.shield_hp,
		"ticks": world.tick_count,
		"kills": int(world.stats.kills),
		"deaths": int(world.stats.deaths),
		"saw_enemy": saw_enemy,
	}
	world.free()
	return result


func _append_result_failures(label: String, result: Dictionary, failures: Array[String]) -> void:
	var lives := int(result["lives"])
	var score := float(result["score"])
	var hp := float(result["hp"])
	var shield_hp := float(result["shield_hp"])
	var problems: Array[String] = []
	if lives < 0:
		problems.append("negative lives")
	if is_nan(score) or score < 0.0:
		problems.append("NaN or negative score")
	if is_nan(hp) or hp < 0.0:
		problems.append("NaN or negative hp")
	if is_nan(shield_hp) or shield_hp < 0.0:
		problems.append("NaN or negative shield hp")
	if not bool(result["saw_enemy"]):
		problems.append("no enemy spawned inside the smoke horizon")
	if not problems.is_empty():
		failures.append("%s: %s (%s)" % [label, ", ".join(problems), _describe(result)])


func _describe(result: Dictionary) -> String:
	return "lives=%d score=%d hp=%.3f shield_hp=%d ticks=%d kills=%d deaths=%d saw_enemy=%s" % [
		int(result["lives"]), int(result["score"]), float(result["hp"]), int(result["shield_hp"]),
		int(result["ticks"]), int(result["kills"]), int(result["deaths"]), str(result["saw_enemy"])]
