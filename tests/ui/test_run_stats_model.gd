extends GutTest
## STATS-1: the run stats / history view-model formats text and shapes rows
## with no Control nodes, tolerating missing keys in run stats and records.

const Model := preload("res://src/ui/run_stats_model.gd")


func test_format_helpers() -> void:
	assert_eq(Model.format_time(0.0), "0:00")
	assert_eq(Model.format_time(5.0), "0:05")
	assert_eq(Model.format_time(65.0), "1:05")
	assert_eq(Model.format_time(90.7), "1:30")
	assert_eq(Model.format_time(3599.0), "59:59")
	assert_eq(Model.format_time(3600.0), "1:00:00")
	assert_eq(Model.format_time(3672.0), "1:01:12")
	assert_eq(Model.format_time(-10.0), "0:00", "negative time clamps to zero")

	assert_eq(Model.format_score(0), "0")
	assert_eq(Model.format_score(999), "999")
	assert_eq(Model.format_score(1000), "1,000")
	assert_eq(Model.format_score(1234567), "1,234,567")
	assert_eq(Model.format_score(-1234), "-1,234")

	assert_eq(Model.format_percent(0.0), "0%")
	assert_eq(Model.format_percent(0.42), "42%")
	assert_eq(Model.format_percent(0.456), "46%")
	assert_eq(Model.format_percent(1.0), "100%")


func test_rows_from_run_stats() -> void:
	var stats := {
		"seed": 4242,
		"score": 123456,
		"sector": 3,
		"total_sectors": 5,
		"kills": 150,
		"max_chain": 22,
		"grazes": 40,
		"capsules": 30,
		"duration_s": 125.0,
	}
	var rows: Array[Dictionary] = Model.build_rows(stats)
	assert_eq(rows.size(), Model.ROW_ORDER.size(), "every present key becomes a row")
	var labels: Array[String] = []
	var values: Array[String] = []
	for row in rows:
		labels.append(String(row["label"]))
		values.append(String(row["value"]))
	assert_eq(labels, ["Score", "Sector", "Kills", "Best chain", "Grazes", "Capsules", "Time", "Seed"])
	assert_eq(values, ["123,456", "3 / 5", "150", "22", "40", "30", "2:05", "4242"])


func test_history_rows_newest_first() -> void:
	var records := [
		{"score": 5000, "mode": "normal", "sector_reached": 5, "duration_s": 300, "won": true, "at_unix": 1700000000},
		{"score": 1234, "mode": "pressure_2", "sector_reached": 2, "duration_s": 90, "won": false, "at_unix": 1700100000},
		{"score": 999, "mode": "daily", "sector_reached": 4, "duration_s": 400, "won": false, "at_unix": 1699900000},
	]
	var rows := Model.history_rows(records, 2)
	assert_eq(rows.size(), 2, "limit caps the history rows")
	assert_eq(rows[0]["title"], "Pressure 2 - Sector 2")
	assert_eq(rows[0]["score"], "1,234")
	assert_eq(rows[0]["result"], "LOSS")
	assert_eq(rows[0]["when"], Time.get_date_string_from_unix_time(1700100000))
	assert_eq(rows[1]["title"], "Normal - Sector 5")
	assert_eq(rows[1]["score"], "5,000")
	assert_eq(rows[1]["result"], "WIN")
	assert_eq(rows[1]["when"], "2023-11-14")
	assert_eq(Model.history_rows(records).size(), 3, "default limit keeps ten or fewer")
	assert_eq(Model.history_rows(records, 0).size(), 0)


func test_missing_keys_do_not_crash() -> void:
	assert_eq(Model.build_rows({}).size(), 0, "no keys means no rows")
	var partial := Model.build_rows({"score": 10, "sector": 2})
	assert_eq(partial.size(), 2)
	assert_eq(partial[0]["label"], "Score")
	assert_eq(partial[0]["value"], "10")
	assert_eq(partial[1]["value"], "2", "sector without a total still renders")

	var empty_history := Model.history_rows([])
	assert_eq(empty_history.size(), 0)
	var blank := Model.history_rows([{}])
	assert_eq(blank.size(), 1)
	assert_eq(blank[0]["title"], "Run")
	assert_eq(blank[0]["score"], "0")
	assert_eq(blank[0]["result"], "LOSS")
	assert_eq(blank[0]["when"], "")
	assert_eq(Model.history_rows([{}], -3).size(), 0)
