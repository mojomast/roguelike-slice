class_name RunTelemetry
extends RefCounted
## In-memory playtest recorder for balance work. It never connects to
## EventBus and never touches the file system on its own; a later ticket wires
## the events and the caller decides when to save.
##
## Events are kept in insertion order up to MAX_EVENTS (the oldest is dropped
## once the cap is reached). summary() folds the recognised event kinds into
## per-sector totals, and to_csv() writes those totals with a fixed header and
## sector-ascending row order.

const MAX_EVENTS := 4096
const CSV_HEADER := "sector,kills,damage_taken,grazes,deaths,capsules,duration_s,score_gain"

const KIND_KILL := "kill"
const KIND_DAMAGE := "damage"
const KIND_GRAZE := "graze"
const KIND_DEATH := "death"
const KIND_CAPSULE := "capsule"
const KIND_SCORE := "score"
const KIND_SECTOR_START := "sector_start"
const KIND_SECTOR_END := "sector_end"

var max_events: int
var _events: Array[Dictionary] = []


func _init(p_max_events: int = MAX_EVENTS) -> void:
	max_events = maxi(0, p_max_events)


## Appends one event. `data` is copied so later caller mutation cannot change
## the record. Unknown kinds are stored but ignored by summary().
func record(kind: String, sector: int, t_s: float, data: Dictionary) -> void:
	if max_events <= 0:
		return
	_events.append({
		"kind": kind,
		"sector": sector,
		"t_s": t_s,
		"data": data.duplicate(true),
	})
	while _events.size() > max_events:
		_events.pop_front()


func event_count() -> int:
	return _events.size()


## Per-sector totals for the recognised event kinds. Sectors whose only events
## are unknown kinds are not listed.
func summary() -> Dictionary:
	var totals: Dictionary = {}
	var first_t: Dictionary = {}
	var last_t: Dictionary = {}
	var start_t: Dictionary = {}

	for event: Dictionary in _events:
		var kind: String = event["kind"]
		if not _is_known(kind):
			continue
		var sector: int = event["sector"]
		var t_s: float = event["t_s"]
		var data: Dictionary = event["data"]
		var row: Dictionary = _row_for(totals, sector)
		if not first_t.has(sector):
			first_t[sector] = t_s
		last_t[sector] = t_s

		match kind:
			KIND_KILL:
				row["kills"] += _count(data)
			KIND_DAMAGE:
				row["damage_taken"] += _amount(data)
			KIND_GRAZE:
				row["grazes"] += _count(data)
			KIND_DEATH:
				row["deaths"] += _count(data)
			KIND_CAPSULE:
				row["capsules"] += _count(data)
			KIND_SCORE:
				row["score_gain"] += _amount(data)
			KIND_SECTOR_START:
				start_t[sector] = t_s
			KIND_SECTOR_END:
				var began: float = start_t.get(sector, first_t[sector])
				row["duration_s"] += t_s - began
				start_t.erase(sector)

	for sector_key: Variant in start_t.keys():
		var open_sector: int = int(sector_key)
		var row: Dictionary = totals[open_sector]
		row["duration_s"] += float(last_t[open_sector]) - float(start_t[open_sector])

	return totals


## Summary rows as CSV with a fixed header, ordered by ascending sector.
func to_csv() -> String:
	var totals := summary()
	var sectors: Array = totals.keys()
	sectors.sort()
	var lines: PackedStringArray = [CSV_HEADER]
	for sector_key: Variant in sectors:
		var sector: int = int(sector_key)
		var row: Dictionary = totals[sector]
		lines.append("%d,%d,%s,%d,%d,%d,%s,%s" % [
			sector,
			row["kills"],
			_fmt(float(row["damage_taken"])),
			row["grazes"],
			row["deaths"],
			row["capsules"],
			_fmt(float(row["duration_s"])),
			_fmt(float(row["score_gain"])),
		])
	return "\n".join(lines)


## Writes to_csv() to `path`. Only called explicitly by the caller; recording
## itself never touches the file system.
func save_csv(path: String) -> Error:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	file.store_string(to_csv())
	file.close()
	return OK


func to_dict() -> Dictionary:
	return {
		"max_events": max_events,
		"events": _events.duplicate(true),
	}


static func from_dict(data: Dictionary) -> RunTelemetry:
	var cap: int = int(data.get("max_events", MAX_EVENTS))
	var telemetry := RunTelemetry.new(cap)
	var events: Array = data.get("events", [])
	for entry: Variant in events:
		if entry is Dictionary:
			var event: Dictionary = entry
			telemetry.record(
				str(event.get("kind", "")),
				int(event.get("sector", 0)),
				float(event.get("t_s", 0.0)),
				event.get("data", {}),
			)
	return telemetry


func _row_for(totals: Dictionary, sector: int) -> Dictionary:
	if not totals.has(sector):
		totals[sector] = {
			"kills": 0,
			"damage_taken": 0.0,
			"grazes": 0,
			"deaths": 0,
			"capsules": 0,
			"duration_s": 0.0,
			"score_gain": 0.0,
		}
	return totals[sector]


func _is_known(kind: String) -> bool:
	return kind in [
		KIND_KILL, KIND_DAMAGE, KIND_GRAZE, KIND_DEATH,
		KIND_CAPSULE, KIND_SCORE, KIND_SECTOR_START, KIND_SECTOR_END,
	]


func _count(data: Dictionary) -> int:
	return int(data.get("count", 1))


func _amount(data: Dictionary) -> float:
	if data.has("amount"):
		return float(data["amount"])
	if data.has("points"):
		return float(data["points"])
	return 1.0


func _fmt(value: float) -> String:
	return "%.6f" % value
