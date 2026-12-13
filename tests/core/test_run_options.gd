extends GutTest
## RunOptions is pure: defaults, constructor validation, mode selection, the
## pressure unlock and the Daily Run seed helpers. Pressure content itself is
## covered by test_pressure.gd; these checks never need a scene.

const FNV1A_ABC := 0x1A47E90B


func test_run_options_defaults() -> void:
	var o := RunOptions.new()
	assert_eq(o.pressure, 0)
	assert_false(o.daily)
	assert_false(o.typing)
	assert_false(o.is_daily())
	assert_eq(o.effective_pressure(), 0)
	assert_eq(o.mode(), RunOptions.MODE_NORMAL)
	assert_eq(o.label(), "Normal")


func test_run_options_constructor_clamps_pressure() -> void:
	assert_eq(RunOptions.new(-9).pressure, 0)
	assert_eq(RunOptions.new(0).pressure, 0)
	assert_eq(RunOptions.new(3).pressure, 3)
	assert_eq(RunOptions.new(99).pressure, RunOptions.MAX_PRESSURE)


func test_run_options_special_modes_play_at_pressure_zero() -> void:
	assert_eq(RunOptions.new(6, true).effective_pressure(), 0)
	assert_eq(RunOptions.new(6, false, true).effective_pressure(), 0)
	assert_eq(RunOptions.new(6).effective_pressure(), 6)


func test_run_options_typing_wins_over_daily() -> void:
	var o := RunOptions.new(2, true, true)
	assert_true(o.typing)
	assert_false(o.daily)
	assert_false(o.is_daily())
	assert_eq(o.mode(), RunOptions.MODE_TYPING)
	assert_eq(o.label(), "Type Pew")


func test_run_options_daily_mode() -> void:
	var o := RunOptions.new(4, true)
	assert_true(o.daily)
	assert_true(o.is_daily())
	assert_eq(o.mode(), RunOptions.MODE_DAILY)
	assert_eq(o.label(), "Daily")
	assert_eq(o.label("20261212"), "Daily 2026-12-12")


func test_run_options_mode_for_helpers() -> void:
	assert_eq(RunOptions.mode_for(0, false), RunOptions.MODE_NORMAL)
	assert_eq(RunOptions.mode_for(2, false), "pressure_2")
	assert_eq(RunOptions.mode_for(0, true), RunOptions.MODE_DAILY)
	assert_eq(RunOptions.mode_for(5, true), RunOptions.MODE_DAILY)
	assert_eq(RunOptions.mode_for(5, false, true), RunOptions.MODE_TYPING)
	assert_eq(RunOptions.mode_for(5, true, true), RunOptions.MODE_TYPING)


func test_run_options_mode_label_helpers() -> void:
	assert_eq(RunOptions.mode_label(0, false), "Normal")
	assert_eq(RunOptions.mode_label(3, false), "Pressure 3")
	assert_eq(RunOptions.mode_label(0, true), "Daily")
	assert_eq(RunOptions.mode_label(0, true, "20260101"), "Daily 2026-01-01")
	assert_eq(RunOptions.mode_label(0, false, "", true), "Type Pew")
	assert_eq(RunOptions.mode_label(7, true, "20260101", true), "Type Pew")


func test_run_options_max_selectable_clamps_to_the_ladder() -> void:
	assert_eq(RunOptions.max_selectable(-1), 0)
	assert_eq(RunOptions.max_selectable(0), 1)
	assert_eq(RunOptions.max_selectable(5), 6)
	assert_eq(RunOptions.max_selectable(RunOptions.MAX_PRESSURE), RunOptions.MAX_PRESSURE)
	assert_eq(RunOptions.max_selectable(42), RunOptions.MAX_PRESSURE)


func test_run_options_pretty_date_formats_only_eight_digits() -> void:
	assert_eq(RunOptions.pretty_date("20261212"), "2026-12-12")
	assert_eq(RunOptions.pretty_date("2026"), "2026")
	assert_eq(RunOptions.pretty_date(""), "")


func test_run_options_fnv1a_is_stable_and_32_bit() -> void:
	assert_eq(RunOptions.fnv1a(""), RunOptions.FNV_OFFSET)
	assert_eq(RunOptions.fnv1a("abc"), FNV1A_ABC)
	assert_eq(RunOptions.fnv1a("spp2-daily:20261212"), RunOptions.fnv1a("spp2-daily:20261212"))
	assert_ne(RunOptions.fnv1a("a"), RunOptions.fnv1a("b"))
	assert_between(RunOptions.fnv1a("anything"), 0, 0xFFFFFFFF)


func test_run_options_daily_seed_is_stable_and_in_range() -> void:
	var a := RunOptions.daily_seed("20261212")
	assert_eq(a, RunOptions.daily_seed("20261212"))
	assert_ne(a, RunOptions.daily_seed("20261213"))
	assert_between(a, 0, RunOptions.DAILY_SEED_RANGE - 1)
	assert_between(RunOptions.daily_seed(""), 0, RunOptions.DAILY_SEED_RANGE - 1)


func test_run_options_pressure_zero_pays_nothing_extra() -> void:
	assert_eq(RunOptions.conditions(0).size(), 0)
	assert_eq(RunOptions.conditions(-3).size(), 0)
	assert_almost_eq(RunOptions.score_factor(0), 1.0, 0.0001)
	assert_eq(RunOptions.score_bonus_percent(0), 0)
