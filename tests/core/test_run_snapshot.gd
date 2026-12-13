extends GutTest

const TEMP_PATH := "user://test_run_snapshot.json"


func after_each() -> void:
	if FileAccess.file_exists(TEMP_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TEMP_PATH))


func test_round_trip_restores_run_state() -> void:
	var run := _make_run()
	var snapshot := RunSnapshot.capture(run)
	var json := RunSnapshot.to_json(snapshot)
	var restored := RunSnapshot.restore(RunSnapshot.from_json(json))
	assert_not_null(restored, str(RunSnapshot.last_errors))
	if restored == null:
		return
	assert_eq_deep(RunSnapshot.capture(restored), snapshot)
	assert_eq_deep(restored.rules().values, run.rules().values)
	assert_eq(restored.mode(), run.mode())
	assert_eq(restored.start_lives(), run.start_lives())
	assert_eq(restored.sector_rng().seed_value, run.sector_rng().seed_value, "next sector uses the same seed")
	assert_eq(restored.sector_rng().randi_range(0, 1 << 30), run.sector_rng().randi_range(0, 1 << 30),
		"next sector RNG sequence is identical")
	assert_eq(RunSnapshot.save(run, TEMP_PATH), OK)
	var loaded := RunSnapshot.load(TEMP_PATH)
	assert_not_null(loaded, str(RunSnapshot.last_errors))
	if loaded != null:
		assert_eq_deep(RunSnapshot.capture(loaded), snapshot)


func test_rejects_wrong_version() -> void:
	var snapshot := RunSnapshot.capture(_make_run())
	snapshot["version"] = RunSnapshot.SNAPSHOT_VERSION + 1
	var errors: Array[String] = []
	var restored := RunSnapshot.restore(snapshot, errors)
	assert_null(restored)
	assert_true(_has_error(errors, "version"), str(errors))
	assert_eq_deep(RunSnapshot.last_errors, errors)


func test_json_is_stable() -> void:
	var first := RunSnapshot.to_json(RunSnapshot.capture(_make_run()))
	var second := RunSnapshot.to_json(RunSnapshot.capture(_make_run()))
	assert_eq(first, second, "equal run states produce byte-identical canonical JSON")
	var reparsed := RunSnapshot.restore(RunSnapshot.from_json(first))
	assert_not_null(reparsed, str(RunSnapshot.last_errors))
	if reparsed != null:
		assert_eq(RunSnapshot.to_json(RunSnapshot.capture(reparsed)), first,
			"a JSON round trip does not change key order or numeric formatting")


func test_missing_keys_are_reported() -> void:
	var snapshot := RunSnapshot.capture(_make_run())
	snapshot.erase("run_seed")
	snapshot.erase("upgrade_ids")
	var errors := RunSnapshot.validate(snapshot)
	assert_eq(errors.size(), 2, str(errors))
	assert_true(_has_error(errors, "run_seed"), str(errors))
	assert_true(_has_error(errors, "upgrade_ids"), str(errors))
	assert_null(RunSnapshot.restore(snapshot))
	assert_eq_deep(RunSnapshot.last_errors, errors)


func _make_run() -> RunState:
	var run := RunState.new(24681357, &"level_1", &"classic")
	run.set_pressure(3)
	var registry := UpgradeRegistry.load_dir()
	run.add_upgrade(registry.get_def(&"extra_ship"))
	run.add_upgrade(registry.get_def(&"rail_driver"))
	run.record_sector({"kills": 17, "grazes": 8, "deaths": 1, "capsules": 23}, 45678, 6, true)
	var offered := run.offered_routes()
	run.choose_route(offered[0].id)
	run.advance()
	return run


func _has_error(errors: Array[String], fragment: String) -> bool:
	for error: String in errors:
		if error.contains(fragment):
			return true
	return false
