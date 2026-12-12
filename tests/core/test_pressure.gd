extends GutTest
## Pew Pressure ladder and the Daily Run: pressure 0 changes nothing, levels
## stack, every condition uses known rule keys, the unlock clamps, and the
## daily seed and gift are stable per date.


func test_ladder_has_eight_named_conditions() -> void:
	var defs := RunOptions.pressure_defs()
	assert_eq(defs.size(), RunOptions.MAX_PRESSURE)
	for k in defs.size():
		var def := defs[k]
		assert_true(def.resource_path.get_file().begins_with("p%d_" % (k + 1)), def.resource_path)
		assert_ne(def.display_name, "")
		assert_ne(def.description, "")
		assert_true("pressure" in def.tags, "%s is tagged pressure" % def.id)


func test_every_pressure_def_only_uses_known_rule_keys() -> void:
	for def in RunOptions.pressure_defs():
		assert_false(def.effects.is_empty(), String(def.id))
		assert_true(def.effects.has("score_mult"), "%s pays more score" % def.id)
		assert_gt(float(def.effects.score_mult), 1.0)
		for key: String in def.effects:
			assert_true(RuleSet.DEFAULTS.has(key), "%s uses unknown key %s" % [def.id, key])
		assert_gt(def.effects.size(), 1, "%s adds a hostile condition besides score" % def.id)


func test_pressure_zero_leaves_rules_unchanged() -> void:
	var plain := RunState.new(7)
	var zero := RunState.new(7)
	zero.set_pressure(0)
	assert_eq_deep(zero.rules().values, plain.rules().values)
	assert_eq_deep(zero.rules().values, RuleSet.DEFAULTS)
	assert_eq(zero.start_lives(), plain.start_lives())
	assert_eq(zero.map_signature(), plain.map_signature())
	assert_eq(zero.mode(), "normal")
	var registry := UpgradeRegistry.load_dir()
	var a := plain.roll_draft(registry)
	var b := zero.roll_draft(registry)
	assert_eq_deep(a.map(func(d: UpgradeDef) -> StringName: return d.id), b.map(func(d: UpgradeDef) -> StringName: return d.id))


func test_levels_apply_cumulatively() -> void:
	var defs := RunOptions.pressure_defs()
	for level in range(1, RunOptions.MAX_PRESSURE + 1):
		var run := RunState.new(3)
		run.set_pressure(level)
		assert_eq(run.pressure_conditions.size(), level)
		assert_eq(run.mode(), "pressure_%d" % level)
		var expected := RuleSet.from_upgrades(defs.slice(0, level))
		assert_eq_deep(run.rules().values, expected.values)
		assert_almost_eq(run.rules().f("score_mult"), RunOptions.score_factor(level), 0.0001)
	assert_eq(RunOptions.score_bonus_percent(1), 15)
	assert_gt(RunOptions.score_bonus_percent(8), RunOptions.score_bonus_percent(7))


func test_pressure_is_hostile() -> void:
	var run := RunState.new(1)
	run.set_pressure(RunOptions.MAX_PRESSURE)
	var rules := run.rules()
	assert_gt(rules.f("bullet_speed_mult"), 1.0)
	assert_gt(rules.f("rank_rate"), 1.0)
	assert_lt(run.start_lives(), RunState.START_LIVES)
	assert_lt(rules.i("shield_hits"), int(RuleSet.DEFAULTS.shield_hits))


func test_unlock_clamps() -> void:
	assert_eq(RunOptions.max_selectable(-1), 0)
	assert_eq(RunOptions.max_selectable(0), 1)
	assert_eq(RunOptions.max_selectable(5), 6)
	assert_eq(RunOptions.max_selectable(8), 8)
	assert_eq(RunOptions.max_selectable(42), 8)


func test_cli_parses_pressure_and_daily() -> void:
	var a := CliArgs.parse(PackedStringArray(["--pressure=5", "--daily"]))
	assert_eq(int(a.pressure), 5)
	assert_true(bool(a.daily))
	assert_eq(int(CliArgs.parse(PackedStringArray(["--pressure=99"])).pressure), 8)
	var none := CliArgs.parse(PackedStringArray())
	assert_eq(int(none.pressure), -1)
	assert_false(bool(none.daily))


func test_fnv1a_matches_reference_vectors() -> void:
	assert_eq(RunOptions.fnv1a(""), 0x811C9DC5)
	assert_eq(RunOptions.fnv1a("a"), 0xE40C292C)
	assert_eq(RunOptions.fnv1a("foobar"), 0xBF9CF968)


func test_daily_seed_is_stable_per_date_and_differs_between_dates() -> void:
	var a := RunOptions.daily_seed("20261212")
	assert_eq(a, RunOptions.daily_seed("20261212"))
	assert_ne(a, RunOptions.daily_seed("20261213"))
	assert_ne(a, RunOptions.daily_seed("20251212"))
	assert_between(a, 0, RunOptions.DAILY_SEED_RANGE - 1)
	assert_eq(RunOptions.today().length(), 8)
	assert_true(RunOptions.today().is_valid_int())


func test_daily_gift_is_deterministic() -> void:
	var registry := UpgradeRegistry.load_dir()
	var gift := RunOptions.daily_gift(registry, "20261212")
	assert_not_null(gift)
	assert_eq(RunOptions.daily_gift(UpgradeRegistry.load_dir(), "20261212"), gift)
	var seen := {}
	for day in range(1, 29):
		seen[RunOptions.daily_gift(registry, "202602%02d" % day).id] = true
	assert_gt(seen.size(), 3, "gifts vary from day to day")


func test_daily_mode_and_labels() -> void:
	var opts := RunOptions.new(4, true)
	assert_eq(opts.effective_pressure(), 0, "daily ignores pressure")
	assert_eq(opts.mode(), "daily")
	assert_eq(RunOptions.new(4, false).mode(), "pressure_4")
	assert_eq(RunOptions.mode_label(0, false), "Normal")
	assert_eq(RunOptions.mode_label(3, false), "Pressure 3")
	assert_eq(RunOptions.mode_label(0, true, "20261212"), "Daily 2026-12-12")
