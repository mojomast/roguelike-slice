extends RefCounted

const SCHEMA_VERSION: int = 1
const REQUIRED_FIELDS: Array[StringName] = [
	&"weapon_slots",
	&"fusion",
	&"health",
	&"score",
	&"inventory",
	&"persistent_modifiers",
	&"run_seed",
	&"cooldowns",
	&"music_position",
]

var _state: Dictionary = {}
var _valid: bool = false
var _validation_error: String = ""
var _result_taken: bool = false


func _init(authoritative_state: Dictionary = {}) -> void:
	_state = authoritative_state.duplicate(true)
	if not _state.has("schema_version"):
		_state["schema_version"] = SCHEMA_VERSION
	_validate()


func is_valid() -> bool:
	return _valid


func validation_error() -> String:
	return _validation_error


func result_taken() -> bool:
	return _result_taken


func to_dict() -> Dictionary:
	return _state.duplicate(true)


func get_score() -> Variant:
	var copy: Dictionary = _state.duplicate(true)
	return copy.get("score", 0)


func get_health() -> Dictionary:
	var value: Variant = _state.get("health", {})
	if value is Dictionary:
		return (value as Dictionary).duplicate(true)
	return {}


func apply_section_result(score_state: Variant, health_state: Dictionary) -> bool:
	if _result_taken or not _valid:
		return false
	_state["score"] = _copy_value(score_state)
	_state["health"] = health_state.duplicate(true)
	return true


func take_result() -> Variant:
	if _result_taken or not _valid:
		return null
	_result_taken = true
	var result: Dictionary = _state.duplicate(true)
	_state.clear()
	return result


func _validate() -> void:
	_valid = false
	if int(_state.get("schema_version", -1)) != SCHEMA_VERSION:
		_validation_error = "unsupported snapshot schema"
		return
	for field: StringName in REQUIRED_FIELDS:
		if not _state.has(field):
			_validation_error = "missing snapshot field: %s" % field
			return
	if not _state["health"] is Dictionary:
		_validation_error = "snapshot health must be a Dictionary"
		return
	_validation_error = ""
	_valid = true


static func _copy_value(value: Variant) -> Variant:
	if value is Dictionary or value is Array:
		return value.duplicate(true)
	return value
