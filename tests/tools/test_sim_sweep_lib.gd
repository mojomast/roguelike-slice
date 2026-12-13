extends GutTest

const SimSweepLib = preload("res://tools/sim_sweep_lib.gd")


func test_parse_args_defaults() -> void:
	var parsed: Dictionary = SimSweepLib.parse_args(PackedStringArray())
	assert_eq(String(parsed.get("error", "")), "")
	assert_eq(parsed.get("levels"), [1, 2, 3, 4, 5])
	assert_eq(int(parsed.get("seeds", 0)), 8)


func test_parse_args_levels_and_seeds() -> void:
	var parsed: Dictionary = SimSweepLib.parse_args(
		PackedStringArray(["--levels=1,3,5", "--seeds=4"]))
	assert_eq(String(parsed.get("error", "")), "")
	assert_eq(parsed.get("levels"), [1, 3, 5])
	assert_eq(int(parsed.get("seeds", 0)), 4)


func test_parse_args_rejects_unknown_level() -> void:
	var parsed: Dictionary = SimSweepLib.parse_args(
		PackedStringArray(["--levels=1,9", "--seeds=2"]))
	var error := String(parsed.get("error", ""))
	assert_ne(error, "")
	assert_true(error.contains("unknown level: 9"), error)


func test_format_rows_is_markdown() -> void:
	var rows: Array[Dictionary] = [
		{"level": 1, "seed": 0, "won": true, "ticks": 600, "kills": 12, "lives_left": 2},
		{"level": 1, "seed": 1, "won": false, "ticks": 900, "kills": 3, "lives_left": 0},
		{"level": 2, "seed": 0, "won": true, "ticks": 300, "kills": 7, "lives_left": 1},
	]
	var text := SimSweepLib.format_rows(rows)
	assert_true(text.begins_with("| Level | Seed | Won | Ticks | Kills | Lives Left |\n"))
	assert_true(text.contains("|---:|---:|---|---:|---:|---:|\n"))
	assert_true(text.contains("| 1 | 0 | true | 600 | 12 | 2 |\n"))
	assert_true(text.contains("| 1 | 1 | false | 900 | 3 | 0 |\n"))
	assert_true(text.contains("| 2 | 0 | true | 300 | 7 | 1 |\n"))
	assert_true(text.contains("Per-level summary\n"))
	assert_true(text.contains("| Level | Clears | Mean Lives Left | Mean Ticks |\n"))
	assert_true(text.contains("|---:|---:|---:|---:|\n"))
	assert_true(text.contains("| 1 | 1 | 1.00 | 750.00 |\n"))
	assert_true(text.contains("| 2 | 1 | 1.00 | 300.00 |"))
