extends GutTest
## TELE-1 contract tests: RunTelemetry aggregates playtest events per sector,
## exports a stable CSV, caps its event ring and ignores unknown kinds.


func test_events_aggregate_per_sector() -> void:
	var telemetry := RunTelemetry.new()
	telemetry.record("sector_start", 1, 0.0, {})
	telemetry.record("kill", 1, 1.0, {})
	telemetry.record("kill", 1, 2.0, {"points": 100})
	telemetry.record("damage", 1, 3.0, {"amount": 2})
	telemetry.record("graze", 1, 4.0, {})
	telemetry.record("graze", 1, 5.0, {"count": 3})
	telemetry.record("capsule", 1, 6.0, {"count": 2})
	telemetry.record("death", 1, 7.0, {})
	telemetry.record("score", 1, 8.0, {"amount": 250})
	telemetry.record("sector_end", 1, 60.0, {})
	telemetry.record("kill", 2, 61.0, {})

	var totals := telemetry.summary()
	assert_eq(totals.size(), 2, "two sectors were recorded")

	var sector_one: Dictionary = totals[1]
	assert_eq(sector_one["kills"], 2)
	assert_eq(sector_one["damage_taken"], 2.0)
	assert_eq(sector_one["grazes"], 4)
	assert_eq(sector_one["deaths"], 1)
	assert_eq(sector_one["capsules"], 2)
	assert_almost_eq(sector_one["duration_s"], 60.0, 0.001)
	assert_eq(sector_one["score_gain"], 250.0)

	var sector_two: Dictionary = totals[2]
	assert_eq(sector_two["kills"], 1)
	assert_almost_eq(sector_two["duration_s"], 0.0, 0.001)


func test_csv_export_is_stable() -> void:
	var telemetry := RunTelemetry.new()
	telemetry.record("sector_start", 2, 0.0, {})
	telemetry.record("kill", 2, 1.0, {})
	telemetry.record("sector_end", 2, 10.0, {})
	telemetry.record("sector_start", 1, 10.0, {})
	telemetry.record("kill", 1, 11.0, {})
	telemetry.record("sector_end", 1, 20.0, {})

	var first := telemetry.to_csv()
	var second := telemetry.to_csv()
	assert_eq(first, second, "repeated exports agree")
	assert_eq(first, RunTelemetry.from_dict(telemetry.to_dict()).to_csv(),
		"a dict round trip preserves the export")

	var lines := first.split("\n")
	assert_eq(lines[0], RunTelemetry.CSV_HEADER)
	assert_eq(lines.size(), 3, "header plus one row per sector")
	assert_true(lines[1].begins_with("1,"), "rows sort by ascending sector")
	assert_true(lines[2].begins_with("2,"))


func test_event_cap_drops_oldest() -> void:
	var telemetry := RunTelemetry.new(3)
	for i in 5:
		telemetry.record("kill", 1, float(i), {})
	assert_eq(telemetry.event_count(), 3)

	var data := telemetry.to_dict()
	var events: Array = data["events"]
	assert_eq(events.size(), 3)
	assert_eq(events[0]["t_s"], 2.0, "oldest events were dropped")
	assert_eq(events[2]["t_s"], 4.0)


func test_unknown_kinds_are_ignored_in_summary() -> void:
	var telemetry := RunTelemetry.new()
	telemetry.record("teleport", 3, 1.0, {})
	assert_true(telemetry.summary().is_empty(), "unknown-only sector is not listed")

	telemetry.record("kill", 3, 2.0, {})
	telemetry.record("teleport", 3, 3.0, {})
	var totals := telemetry.summary()
	assert_eq(totals.size(), 1)
	assert_eq(totals[3]["kills"], 1)
