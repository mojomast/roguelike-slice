class_name RunSnapshot
extends RefCounted

const SNAPSHOT_VERSION := 1
const DEFAULT_PATH := "user://run_snapshot.json"
const REQUIRED_KEYS := [
	"version", "run_seed", "sector", "rank_bonus", "deck_id", "start_level_id",
	"mode", "pressure", "daily_date", "score", "stats", "upgrade_ids",
	"current_route_id", "active_route_id", "visited_route_ids",
]
const INTEGER_KEYS := ["version", "run_seed", "sector", "rank_bonus", "pressure", "score", "campaign_start"]
const STRING_KEYS := [
	"deck_id", "start_level_id", "mode", "daily_date", "current_route_id", "active_route_id",
]
const ARRAY_KEYS := ["upgrade_ids", "visited_route_ids"]

static var last_errors: Array[String] = []


static func capture(run_state: RunState) -> Dictionary:
	if run_state == null:
		return {}
	# Refresh behaviour state before either representation serializes it. The
	# build rows and executor envelope must describe the same instant.
	var executor_state: Dictionary = run_state.rack.capture_executor() \
		if run_state.rack != null else {}
	return {
		"version": SNAPSHOT_VERSION,
		"run_seed": run_state.run_seed,
		"sector": run_state.sector,
		"rank_bonus": run_state.rank_bonus,
		"deck_id": String(run_state.deck_id),
		"start_level_id": String(run_state.start_level_id),
		"campaign_start": run_state.campaign_start,
		"mode": run_state.mode(),
		"pressure": run_state.pressure,
		"daily_date": run_state.daily_date,
		"score": run_state.score,
		"stats": run_state.stats.duplicate(true),
		"upgrade_ids": _strings(run_state.upgrade_ids),
		"current_route_id": String(run_state.current_route.id) if run_state.current_route != null else "",
		"active_route_id": String(run_state.active_route.id) if run_state.active_route != null else "",
		"visited_route_ids": _strings(run_state.visited_route_ids),
		"weapon_slots": run_state.rack.to_snapshot() if run_state.rack != null else [],
		"active_weapon_slot": run_state.rack.active if run_state.rack != null else 0,
		"weapon_executor": executor_state,
		"weapon_opening_done": run_state.weapon_opening_done,
		"weapon_offer_sector": run_state.weapon_offer_sector,
	}


static func validate(snapshot: Dictionary) -> Array[String]:
	var errors: Array[String] = []
	for key: String in REQUIRED_KEYS:
		if not snapshot.has(key):
			errors.append("missing required key '%s'" % key)
	if snapshot.has("version") and _is_integer(snapshot["version"]):
		var version := int(snapshot["version"])
		if version != SNAPSHOT_VERSION:
			errors.append("unsupported snapshot version %d; expected %d" % [version, SNAPSHOT_VERSION])
	for key: String in INTEGER_KEYS:
		if snapshot.has(key) and not _is_integer(snapshot[key]):
			errors.append("key '%s' must be an integer" % key)
	for key: String in STRING_KEYS:
		if snapshot.has(key) and typeof(snapshot[key]) != TYPE_STRING:
			errors.append("key '%s' must be a string" % key)
	for key: String in ARRAY_KEYS:
		if snapshot.has(key):
			if typeof(snapshot[key]) != TYPE_ARRAY:
				errors.append("key '%s' must be an array of strings" % key)
			else:
				var values: Array = snapshot[key]
				for value: Variant in values:
					if typeof(value) != TYPE_STRING:
						errors.append("key '%s' must contain only strings" % key)
						break
	if snapshot.has("stats"):
		if typeof(snapshot["stats"]) != TYPE_DICTIONARY:
			errors.append("key 'stats' must be a dictionary of integers")
		else:
			var stats: Dictionary = snapshot["stats"]
			for key: Variant in stats:
				if typeof(key) != TYPE_STRING or not _is_integer(stats[key]):
					errors.append("key 'stats' must contain only integer values with string keys")
					break
	if _is_integer(snapshot.get("sector")):
		var sector := int(snapshot["sector"])
		if sector < 0 or sector >= RunState.TOTAL_SECTORS:
			errors.append("key 'sector' must be between 0 and %d" % (RunState.TOTAL_SECTORS - 1))
	if _is_integer(snapshot.get("pressure")):
		var pressure := int(snapshot["pressure"])
		if pressure < 0 or pressure > RunOptions.MAX_PRESSURE:
			errors.append("key 'pressure' must be between 0 and %d" % RunOptions.MAX_PRESSURE)
	return errors


static func restore(snapshot: Dictionary, errors: Array[String] = []) -> RunState:
	errors.clear()
	errors.append_array(validate(snapshot))
	last_errors = errors.duplicate()
	if not errors.is_empty():
		return null
	var campaign_start := 1
	if snapshot.has("campaign_start"):
		campaign_start = int(snapshot["campaign_start"])
	var run := RunState.new(int(snapshot["run_seed"]), StringName(snapshot["start_level_id"]),
		StringName(snapshot["deck_id"]), campaign_start)
	run.sector = int(snapshot["sector"])
	run.rank_bonus = int(snapshot["rank_bonus"])
	run.score = int(snapshot["score"])
	run.set_pressure(int(snapshot["pressure"]))
	run.daily_date = String(snapshot["daily_date"])
	run.stats.clear()
	var stats: Dictionary = snapshot["stats"]
	for key: String in stats:
		run.stats[key] = int(stats[key])
	var registry := UpgradeRegistry.load_dir()
	var slotted := false
	if snapshot.has("weapon_slots") and typeof(snapshot["weapon_slots"]) == TYPE_ARRAY:
		var rows: Array = snapshot["weapon_slots"]
		if not rows.is_empty():
			run.rack.from_snapshot(rows, registry)
			run.rack.active = clampi(int(snapshot.get("active_weapon_slot", 0)), 0, WeaponRack.COUNT - 1)
			WeaponRack.rebind(run)
			slotted = true
	var saved_executor: Variant = snapshot.get("weapon_executor", {})
	run.weapon_opening_done = bool(snapshot.get("weapon_opening_done", true))
	run.weapon_offer_sector = int(snapshot.get("weapon_offer_sector", -1))
	if saved_executor is Dictionary:
		run.rack.restore_executor(saved_executor as Dictionary)
	if not slotted:
		var upgrade_ids: Array = snapshot["upgrade_ids"]
		for id_text: String in upgrade_ids:
			var def := registry.get_def(StringName(id_text))
			if def == null:
				errors.append("unknown upgrade id '%s'" % id_text)
			else:
				run.add_upgrade(def)
	var current_id := StringName(String(snapshot["current_route_id"]))
	var current := run.route_by_id(current_id)
	if current == null:
		errors.append("unknown current route id '%s'" % String(current_id))
	else:
		run.current_route = current
	var active_id := StringName(String(snapshot["active_route_id"]))
	if active_id == &"":
		run.active_route = null
	else:
		var active := run.route_by_id(active_id)
		if active == null:
			errors.append("unknown active route id '%s'" % String(active_id))
		else:
			run.active_route = active
	run.visited_route_ids.clear()
	var visited_ids: Array = snapshot["visited_route_ids"]
	for id_text: String in visited_ids:
		run.visited_route_ids.append(StringName(id_text))
	if run.mode() != String(snapshot["mode"]):
		errors.append("mode '%s' does not match pressure and daily_date" % String(snapshot["mode"]))
	last_errors = errors.duplicate()
	if not errors.is_empty():
		return null
	return run


static func to_json(snapshot: Dictionary) -> String:
	return JSON.stringify(snapshot, "", true, true)


static func from_json(text: String) -> Dictionary:
	last_errors.clear()
	var parser := JSON.new()
	var error := parser.parse(text)
	if error != OK:
		last_errors.append("invalid JSON at line %d: %s" % [parser.get_error_line(), parser.get_error_message()])
		return {}
	if typeof(parser.data) != TYPE_DICTIONARY:
		last_errors.append("snapshot JSON must contain an object")
		return {}
	var snapshot: Dictionary = parser.data
	last_errors = validate(snapshot)
	if not last_errors.is_empty():
		return {}
	return snapshot


static func save(run_state: RunState, path: String = DEFAULT_PATH) -> Error:
	last_errors.clear()
	if run_state == null:
		last_errors.append("cannot save a null RunState")
		return ERR_INVALID_PARAMETER
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		var error := FileAccess.get_open_error()
		last_errors.append("could not open snapshot for writing (error %d)" % error)
		return error
	file.store_string(to_json(capture(run_state)))
	var error := file.get_error()
	file.close()
	if error != OK:
		last_errors.append("could not write snapshot (error %d)" % error)
	return error


static func load(path: String = DEFAULT_PATH) -> RunState:
	last_errors.clear()
	if not FileAccess.file_exists(path):
		last_errors.append("snapshot file does not exist")
		return null
	var snapshot := from_json(FileAccess.get_file_as_string(path))
	if snapshot.is_empty():
		return null
	return restore(snapshot)


static func _strings(values: Array) -> Array[String]:
	var out: Array[String] = []
	for value: Variant in values:
		out.append(String(value))
	return out


static func _is_integer(value: Variant) -> bool:
	if typeof(value) == TYPE_INT:
		return true
	if typeof(value) != TYPE_FLOAT:
		return false
	var number := float(value)
	return not is_nan(number) and not is_inf(number) and number == floor(number)
