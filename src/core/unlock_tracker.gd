class_name UnlockTracker
extends RefCounted

const DEFAULT_UNLOCKS: Array[Dictionary] = [
	{
		"id": "first_run",
		"title": "Launch Day",
		"description": "Complete your first run.",
		"stat": "runs_played",
		"op": ">=",
		"threshold": 1.0,
	},
	{
		"id": "first_win",
		"title": "Core Breaker",
		"description": "Win your first run.",
		"stat": "runs_won",
		"op": ">=",
		"threshold": 1.0,
	},
	{
		"id": "ten_runs",
		"title": "Regular Pilot",
		"description": "Complete ten runs.",
		"stat": "runs_played",
		"op": ">=",
		"threshold": 10.0,
	},
	{
		"id": "five_wins",
		"title": "Veteran Pilot",
		"description": "Win five runs.",
		"stat": "runs_won",
		"op": ">=",
		"threshold": 5.0,
	},
	{
		"id": "first_fusion",
		"title": "Mixed Payload",
		"description": "Ignite your first fusion.",
		"stat": "fusions_ignited",
		"op": ">=",
		"threshold": 1.0,
	},
	{
		"id": "fusion_master",
		"title": "Fusion Master",
		"description": "Ignite twenty-five fusions.",
		"stat": "fusions_ignited",
		"op": ">=",
		"threshold": 25.0,
	},
	{
		"id": "pressure_four",
		"title": "Under Pressure",
		"description": "Clear Pew Pressure 4.",
		"stat": "highest_pressure_cleared",
		"op": ">=",
		"threshold": 4.0,
	},
	{
		"id": "high_score",
		"title": "Score Hunter",
		"description": "Score more than 100,000 points.",
		"stat": "best_score",
		"op": ">",
		"threshold": 100000.0,
	},
]

var _defs: Dictionary = {}
var _order: Array[String] = []
var _unlocked: Dictionary = {}
var _unlocked_order: Array[String] = []


func _init(with_defaults: bool = true) -> void:
	if with_defaults:
		for row: Dictionary in DEFAULT_UNLOCKS:
			register(_def_from_row(row))


func register(def: UnlockDef) -> void:
	if def == null or def.id.is_empty():
		return
	if not _defs.has(def.id):
		_order.append(def.id)
	_defs[def.id] = def


func evaluate(stats: Dictionary) -> Array[String]:
	var newly_unlocked: Array[String] = []
	for id: String in _order:
		if _unlocked.has(id):
			continue
		var def: UnlockDef = _defs[id] as UnlockDef
		if _matches(def, stats):
			_unlocked[id] = true
			_unlocked_order.append(id)
			newly_unlocked.append(id)
	return newly_unlocked


func unlocked_ids() -> Array[String]:
	return _unlocked_order.duplicate()


func is_unlocked(id: String) -> bool:
	return _unlocked.has(id)


func title_of(id: String) -> String:
	if not _defs.has(id):
		return id
	var def: UnlockDef = _defs[id] as UnlockDef
	if def.title.is_empty():
		return id
	return def.title


func progress(id: String, stats: Dictionary) -> float:
	if _unlocked.has(id):
		return 1.0
	if not _defs.has(id):
		return 0.0
	var def: UnlockDef = _defs[id] as UnlockDef
	if _matches(def, stats):
		return 1.0
	if def.threshold <= 0.0:
		return 0.0
	var value: float = float(stats.get(def.stat, 0.0))
	return clampf(value / def.threshold, 0.0, 1.0)


func to_dict() -> Dictionary:
	return {"unlocked": unlocked_ids()}


func from_dict(data: Dictionary) -> void:
	_unlocked.clear()
	_unlocked_order.clear()
	var saved: Variant = data.get("unlocked", [])
	if not saved is Array and not saved is PackedStringArray:
		return
	for id: Variant in saved:
		var unlock_id: String = str(id)
		if not unlock_id.is_empty() and not _unlocked.has(unlock_id):
			_unlocked[unlock_id] = true
			_unlocked_order.append(unlock_id)


static func _def_from_row(row: Dictionary) -> UnlockDef:
	var def := UnlockDef.new()
	def.id = str(row.get("id", ""))
	def.title = str(row.get("title", ""))
	def.description = str(row.get("description", ""))
	def.stat = str(row.get("stat", ""))
	def.op = str(row.get("op", ">="))
	def.threshold = float(row.get("threshold", 0.0))
	return def


static func _matches(def: UnlockDef, stats: Dictionary) -> bool:
	var value: float = float(stats.get(def.stat, 0.0))
	match def.op:
		">=":
			return value >= def.threshold
		">":
			return value > def.threshold
		"==":
			return value == def.threshold
		_:
			return false
