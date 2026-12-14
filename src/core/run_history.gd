class_name RunHistory
extends RefCounted
## A bounded, oldest-first log of finished runs plus aggregate stats for the
## title and end screens. Records are plain dictionaries handed in by the
## caller; this module never reads the clock or the RNG.
##
## Persists to `user://run_history.json` as JSON. Tests point `save()`/`load()`
## at a temp path so the player's file is never touched. Unknown keys are
## dropped and missing or wrong-typed keys fall back to defaults on load, so an
## old or hand-edited file can never break the game.

const MAX_RECORDS := 50
const VERSION := 1
const DEFAULT_PATH := "user://run_history.json"

## How many records are kept; adding past this drops the oldest.
var max_records: int = MAX_RECORDS
## The file this history was last saved to or loaded from.
var path: String = DEFAULT_PATH

var _records: Array[Dictionary] = []


## Appends a finished run. Missing keys get their defaults and unknown keys are
## dropped, so `records()` always has the canonical shape.
func add(record: Dictionary) -> void:
	_records.append(_normalize(record))
	_trim()


func size() -> int:
	return _records.size()


## Every record, oldest first. A deep copy, so callers cannot mutate the log.
func records() -> Array[Dictionary]:
	return _records.duplicate(true)


## Aggregate stats over the most recent `last_n` records (all when <= 0). An
## empty window reports zeroes and an empty `best_by_mode`.
func summary(last_n: int = 10) -> Dictionary:
	var window := _recent(last_n)
	var out: Dictionary = {
		"best_score": 0,
		"average_score": 0.0,
		"win_rate": 0.0,
		"runs": window.size(),
		"average_duration_s": 0.0,
		"best_by_mode": {},
	}
	if window.is_empty():
		return out
	var total_score := 0
	var total_duration := 0.0
	var wins := 0
	var best_score := 0
	var best_by_mode: Dictionary = {}
	for record: Dictionary in window:
		var score := int(record.get("score", 0))
		total_score += score
		total_duration += float(record.get("duration_s", 0.0))
		if bool(record.get("won", false)):
			wins += 1
		if score > best_score:
			best_score = score
		var mode := String(record.get("mode", ""))
		if score > int(best_by_mode.get(mode, 0)):
			best_by_mode[mode] = score
	var runs := window.size()
	out["best_score"] = best_score
	out["average_score"] = float(total_score) / float(runs)
	out["win_rate"] = float(wins) / float(runs)
	out["average_duration_s"] = total_duration / float(runs)
	out["best_by_mode"] = best_by_mode
	return out


## Serialises the whole log with a format version.
func to_dict() -> Dictionary:
	var list: Array[Dictionary] = []
	for record: Dictionary in _records:
		list.append(record.duplicate(true))
	return {
		"version": VERSION,
		"records": list,
	}


## Replaces the log from parsed JSON. Tolerant: a non-dictionary, an unknown
## version or a non-array `records` leaves defaults; entries that are not
## dictionaries are skipped.
func from_dict(data: Variant) -> void:
	_records.clear()
	if not data is Dictionary:
		return
	var raw: Variant = (data as Dictionary).get("records", [])
	if not raw is Array:
		return
	for entry: Variant in raw:
		if entry is Dictionary:
			_records.append(_normalize(entry as Dictionary))
	_trim()


## Writes the log as JSON. Returns the FileAccess error on failure.
func save(p_path: String = DEFAULT_PATH) -> Error:
	path = p_path
	var file := FileAccess.open(p_path, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	file.store_string(JSON.stringify(to_dict()))
	file.close()
	return OK


## Reads the log from JSON. A missing file leaves the log empty and returns
## ERR_FILE_NOT_FOUND; unparseable text returns ERR_PARSE_ERROR.
func load(p_path: String = DEFAULT_PATH) -> Error:
	path = p_path
	_records.clear()
	if not FileAccess.file_exists(p_path):
		return ERR_FILE_NOT_FOUND
	var text := FileAccess.get_file_as_string(p_path)
	if text.is_empty():
		return ERR_PARSE_ERROR
	var parsed: Variant = JSON.parse_string(text)
	if parsed == null:
		return ERR_PARSE_ERROR
	from_dict(parsed)
	return OK


func _trim() -> void:
	var limit := maxi(max_records, 1)
	while _records.size() > limit:
		_records.pop_front()


func _recent(last_n: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var count := last_n
	if count <= 0 or count > _records.size():
		count = _records.size()
	var start := _records.size() - count
	for i in range(start, _records.size()):
		out.append(_records[i])
	return out


static func _normalize(record: Dictionary) -> Dictionary:
	return {
		"score": _as_int(record.get("score"), 0),
		"mode": _as_string(record.get("mode"), ""),
		"seed": _as_int(record.get("seed"), 0),
		"sector_reached": _as_int(record.get("sector_reached"), 0),
		"duration_s": _as_float(record.get("duration_s"), 0.0),
		"won": _as_bool(record.get("won"), false),
		"lives_lost": _as_int(record.get("lives_lost"), 0),
		"at_unix": _as_int(record.get("at_unix"), 0),
		"difficulty": _as_string(record.get("difficulty"), "normal"),
	}


static func _as_int(value: Variant, fallback: int) -> int:
	if value is int:
		return int(value)
	if value is float:
		return int(value)
	return fallback


static func _as_float(value: Variant, fallback: float) -> float:
	if value is float:
		return float(value)
	if value is int:
		return float(value)
	return fallback


static func _as_bool(value: Variant, fallback: bool) -> bool:
	if value is bool:
		return bool(value)
	return fallback


static func _as_string(value: Variant, fallback: String) -> String:
	if value is String:
		return String(value)
	if value is StringName:
		return String(value)
	return fallback
