extends GutTest
## TST-26 coverage pass: current-behaviour tests for headless-safe core helpers
## that had little or no direct coverage. No production code is exercised
## outside pure/headless paths (no window, GPU, audio device or scene tree).


func _rules_with(effects: Dictionary) -> RuleSet:
	var rules := RuleSet.new()
	var upgrade := UpgradeDef.new()
	upgrade.effects = effects
	rules.apply(upgrade)
	return rules


func test_coverage_file_loads_and_runs() -> void:
	assert_true(true)


# --- CliArgs ----------------------------------------------------------------

func test_cli_args_defaults_include_option_flags() -> void:
	var a := CliArgs.parse(PackedStringArray())
	assert_eq(int(a.seed), -1)
	assert_eq(int(a.pressure), -1)
	assert_false(bool(a.daily))
	assert_false(bool(a.typepew))
	assert_false(bool(a.skip_intro))
	assert_eq(String(a.skin), "")
	assert_eq(String(a.level), "")


func test_cli_args_pressure_clamps_to_ladder() -> void:
	assert_eq(int(CliArgs.parse(PackedStringArray(["--pressure=-4"])).pressure), 0)
	assert_eq(int(CliArgs.parse(PackedStringArray(["--pressure=999"])).pressure), RunOptions.MAX_PRESSURE)


func test_cli_args_parses_typepew_skip_intro_and_negative_seed() -> void:
	var a := CliArgs.parse(PackedStringArray(["--typepew", "--skip-intro", "--seed=-7"]))
	assert_true(bool(a.typepew))
	assert_true(bool(a.skip_intro))
	assert_eq(int(a.seed), -7)
	assert_false(bool(a.daily))


func test_cli_args_ignores_unknown_flags() -> void:
	var a := CliArgs.parse(PackedStringArray(["--nonsense", "bare", "--autoplay"]))
	assert_true(bool(a.autoplay))
	assert_eq(int(a.seed), -1)
	assert_eq(String(a.level), "")
	assert_false(bool(a.film))


# --- ScoreKeeper ------------------------------------------------------------

func test_score_keeper_graze_scales_by_score_mult() -> void:
	var s := ScoreKeeper.new()
	var rules := _rules_with({"score_mult": 2.0})
	s.add_graze(3, rules)
	assert_eq(s.score, ScoreKeeper.GRAZE_POINTS * 3 * 2)
	assert_eq(s.chain, 0, "grazes do not build the kill chain")


func test_score_keeper_cancel_uses_chain_multiplier() -> void:
	var s := ScoreKeeper.new()
	var rules := RuleSet.new()
	s.add_kill(100, rules)
	var before := s.score
	var mult := s.multiplier()
	s.add_cancel(2, rules)
	assert_eq(s.score, before + int(ScoreKeeper.CANCEL_POINTS * 2 * mult * rules.f("score_mult")))


func test_score_keeper_overflow_pays_without_chain() -> void:
	var s := ScoreKeeper.new()
	var rules := _rules_with({"score_mult": 2.0})
	assert_eq(s.add_overflow(25, rules), 50)
	assert_eq(s.score, 50)
	assert_eq(s.chain, 0, "overflow points never build the chain")
	assert_eq(s.max_chain, 0)


func test_score_keeper_emits_score_changed() -> void:
	var s := ScoreKeeper.new()
	var rules := RuleSet.new()
	watch_signals(EventBus)
	s.add_kill(100, rules)
	assert_signal_emitted(EventBus, "score_changed")
	var params: Array = get_signal_parameters(EventBus, "score_changed")
	assert_eq(int(params[0]), 120)
	assert_eq(int(params[1]), 100)
	assert_almost_eq(float(params[2]), 1.2, 0.0001)
	assert_eq(int(params[3]), 1)


# --- ResourceDirectory ------------------------------------------------------

func test_resource_directory_missing_dir_index_is_empty() -> void:
	assert_eq(ResourceDirectory.index_by_id("res://data/definitely_missing").size(), 0)


func test_resource_directory_loads_in_filename_order() -> void:
	var all := ResourceDirectory.load_all("res://data/weapons")
	assert_gte(all.size(), 1)
	var names: Array[String] = []
	for res: Resource in all:
		names.append(res.resource_path.get_file())
	var sorted_names := names.duplicate()
	sorted_names.sort()
	assert_eq(names, sorted_names)


func test_resource_directory_index_matches_loaded_resources() -> void:
	var all := ResourceDirectory.load_all("res://data/weapons")
	var index := ResourceDirectory.index_by_id("res://data/weapons")
	assert_eq(index.size(), all.size())
	assert_true(index.has(&"shot"))


# --- RunOptions -------------------------------------------------------------

func test_run_options_constructor_clamps_pressure() -> void:
	assert_eq(RunOptions.new(-5).pressure, 0)
	assert_eq(RunOptions.new(99).pressure, RunOptions.MAX_PRESSURE)
	var plain := RunOptions.new()
	assert_eq(plain.pressure, 0)
	assert_false(plain.daily)
	assert_false(plain.typing)


func test_run_options_typing_wins_over_daily() -> void:
	var opts := RunOptions.new(4, true, true)
	assert_true(opts.typing)
	assert_false(opts.is_daily())
	assert_eq(opts.effective_pressure(), 0)
	assert_eq(opts.mode(), RunOptions.MODE_TYPING)
	assert_eq(opts.label("20261212"), "Type Pew")
	assert_eq(RunOptions.mode_for(4, true, true), RunOptions.MODE_TYPING)


func test_run_options_pretty_date_handles_edges() -> void:
	assert_eq(RunOptions.pretty_date("20261212"), "2026-12-12")
	assert_eq(RunOptions.pretty_date("bad"), "bad")
	assert_eq(RunOptions.pretty_date(""), "")


func test_run_options_conditions_and_factor_clamp() -> void:
	assert_eq(RunOptions.conditions(0).size(), 0)
	assert_eq(RunOptions.conditions(99).size(), RunOptions.MAX_PRESSURE)
	assert_almost_eq(RunOptions.score_factor(0), 1.0, 0.0001)
	assert_eq(RunOptions.score_bonus_percent(0), 0)


# --- RunFlowHelpers ---------------------------------------------------------

func test_run_flow_helpers_valid_start_level_accepts_known_and_rejects_unknown() -> void:
	assert_eq(RunFlowHelpers.valid_start_level(""), &"")
	assert_eq(RunFlowHelpers.valid_start_level("level_1"), &"level_1")
	assert_eq(RunFlowHelpers.valid_start_level("no_such_level"), &"")


func test_run_flow_helpers_resolve_seed_prefers_requested_then_cli() -> void:
	var a := RunFlowHelpers.resolve_run_seed(123, 99, false)
	assert_eq(int(a.seed), 123)
	assert_eq(int(a.cli_seed), 99)
	assert_eq(String(a.date), "")
	var b := RunFlowHelpers.resolve_run_seed(-1, 456, false)
	assert_eq(int(b.seed), 456)
	assert_eq(int(b.cli_seed), -1)
	var c := RunFlowHelpers.resolve_run_seed(7, 456, false)
	assert_eq(int(c.seed), 7, "an explicit retry seed wins over the CLI seed")


func test_run_flow_helpers_daily_uses_date_seed() -> void:
	var today := RunOptions.today()
	var r := RunFlowHelpers.resolve_run_seed(123, 99, true)
	assert_eq(int(r.seed), RunOptions.daily_seed(today))
	assert_eq(String(r.date), today)


func test_run_flow_helpers_copy_upgrade_defs_filters_and_clears() -> void:
	var out: Array[UpgradeDef] = [UpgradeDef.new()]
	var a := UpgradeDef.new()
	a.id = &"a"
	var b := UpgradeDef.new()
	b.id = &"b"
	RunFlowHelpers.copy_upgrade_defs_from([a, "not an upgrade", b], out)
	assert_eq(out.size(), 2)
	assert_same(out[0], a)
	assert_same(out[1], b)


# --- RunController static helpers ------------------------------------------

func test_run_controller_rules_with_modifier_delegates() -> void:
	var base := RuleSet.new()
	var modifier := ModifierDef.new()
	modifier.id = &"m"
	modifier.effects = {"score_mult": 1.5}
	var patched := RunController.rules_with_modifier(base, modifier)
	assert_ne(patched, base)
	assert_almost_eq(patched.f("score_mult"), 1.5, 0.0001)
	assert_almost_eq(base.f("score_mult"), 1.0, 0.0001, "base rules stay unmodified")


func test_run_controller_autoplay_route_picks_first_or_null() -> void:
	var run := RunState.new(3)
	var offer := run.offered_routes()
	assert_gt(offer.size(), 0)
	assert_same(RunController.autoplay_pick_route(offer), offer[0])
	var empty: Array[RunState.RouteNode] = []
	assert_null(RunController.autoplay_pick_route(empty))


func test_run_controller_random_seed_is_bounded() -> void:
	var s := RunController.random_seed()
	assert_between(s, 0, 999999)
