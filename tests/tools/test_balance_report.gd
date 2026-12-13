extends GutTest

const BalanceReport = preload("res://tools/balance_report.gd")


func test_parse_args_level_and_seed_range() -> void:
	var parsed := BalanceReport.parse_args(PackedStringArray(["--level=3", "--seeds=0-7"]))
	assert_eq(String(parsed.get("error", "")), "")
	assert_eq(parsed.get("level_id"), &"level_3")
	assert_eq(parsed.get("seeds"), [0, 1, 2, 3, 4, 5, 6, 7])


func test_parse_args_seed_list() -> void:
	var parsed := BalanceReport.parse_args(PackedStringArray(["--level=level_4", "--seeds=2,5,11"]))
	assert_eq(String(parsed.get("error", "")), "")
	assert_eq(parsed.get("level_id"), &"level_4")
	assert_eq(parsed.get("seeds"), [2, 5, 11])


func test_summary_maths() -> void:
	var rows: Array[Dictionary] = [
		{"seed": 0, "won": true, "ticks": 600},
		{"seed": 1, "won": false, "ticks": 9000},
		{"seed": 2, "won": true, "ticks": 1200},
	]
	var summary := BalanceReport.summarize(rows)
	assert_eq(int(summary.get("runs", 0)), 3)
	assert_eq(int(summary.get("wins", 0)), 2)
	assert_almost_eq(float(summary.get("win_rate", 0.0)), 2.0 / 3.0, 0.0001)
	assert_almost_eq(float(summary.get("mean_clear_ticks", 0.0)), 900.0, 0.0001)
	assert_eq(int(summary.get("max_clear_ticks", 0)), 1200)
	assert_almost_eq(float(summary.get("mean_clear_seconds", 0.0)), 15.0, 0.0001)
	assert_almost_eq(float(summary.get("max_clear_seconds", 0.0)), 20.0, 0.0001)


func test_unknown_level_is_rejected() -> void:
	var parsed := BalanceReport.parse_args(PackedStringArray(["--level=999", "--seeds=0"]))
	assert_eq(String(parsed.get("error", "")), "")
	assert_null(BalanceReport.find_level(parsed.get("level_id", &"")))
