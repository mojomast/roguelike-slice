class_name AchievementRules
extends RefCounted
## Data-driven achievement evaluator. Rules are plain Dictionaries so a later
## persistence ticket can ship them as data; nothing here talks to a platform
## SDK, the scene tree or the clock.
##
## A rule is `{id: String, stat: String, op: ">=" | "==", value: Variant}`.
## A compound rule adds `all_of: Array` of condition dictionaries (and may also
## carry its own stat condition). Each id unlocks at most once per instance.

const OP_AT_LEAST := ">="
const OP_EQUALS := "=="
const OPS: Array[String] = [OP_AT_LEAST, OP_EQUALS]

var _rules: Array[Dictionary] = []
var _invalid: Array[Dictionary] = []
var _unlocked: PackedStringArray = PackedStringArray()


## Replaces the rule table and clears unlock state. Invalid rules are dropped
## from evaluation and kept for invalid_rules().
func define(rules: Array) -> void:
	_rules.clear()
	_invalid.clear()
	_unlocked = PackedStringArray()
	for raw: Variant in rules:
		if not raw is Dictionary:
			_invalid.append({"rule": raw, "reason": "rule is not a dictionary"})
			continue
		var rule: Dictionary = raw
		var reason := _invalid_reason(rule)
		if not reason.is_empty():
			var copy := rule.duplicate(true)
			copy["_reason"] = reason
			_invalid.append(copy)
			continue
		_rules.append(rule.duplicate(true))


## Unlocks every satisfied rule and returns the ids unlocked by this call.
func evaluate(stats: Dictionary) -> Array:
	var newly: Array = []
	for rule: Dictionary in _rules:
		var id: String = str(rule.get("id", ""))
		if id.is_empty() or _unlocked.has(id):
			continue
		if _rule_met(rule, stats):
			_unlocked.append(id)
			newly.append(id)
	return newly


## 0..1 completion of one rule; compound rules report the minimum part.
func progress(id: String, stats: Dictionary) -> float:
	var rule := _find(id)
	if rule.is_empty():
		return 0.0
	return _rule_progress(rule, stats)


func unlocked() -> Array:
	return Array(_unlocked)


func invalid_rules() -> Array:
	return _invalid.duplicate(true)


func to_dict() -> Dictionary:
	return {"rules": _rules.duplicate(true), "unlocked": Array(_unlocked)}


## Restores rules and unlock state written by to_dict(). Unknown ids are ignored
## so a stale save cannot invent an achievement.
func from_dict(data: Dictionary) -> void:
	var raw_rules: Variant = data.get("rules", [])
	var rules: Array = []
	if raw_rules is Array:
		rules = raw_rules
	define(rules)
	var raw_ids: Variant = data.get("unlocked", [])
	if not raw_ids is Array:
		return
	for raw: Variant in raw_ids:
		var id: String = str(raw)
		if id.is_empty() or _unlocked.has(id) or _find(id).is_empty():
			continue
		_unlocked.append(id)


func _find(id: String) -> Dictionary:
	for rule: Dictionary in _rules:
		if str(rule.get("id", "")) == id:
			return rule
	return {}


func _invalid_reason(rule: Dictionary) -> String:
	if str(rule.get("id", "")).is_empty():
		return "missing id"
	var parts := _parts_of(rule)
	if parts.is_empty():
		return "missing stat"
	for part: Variant in parts:
		if not part is Dictionary:
			return "condition is not a dictionary"
		var cond: Dictionary = part
		if str(cond.get("stat", "")).is_empty():
			return "missing stat"
		var op: String = str(cond.get("op", ""))
		if not OPS.has(op):
			return "unknown op: %s" % op
		if not cond.has("value"):
			return "missing value"
	return ""


## Leaf rules are their own single part; compound rules take all_of plus an
## optional own stat condition.
func _parts_of(rule: Dictionary) -> Array:
	var parts: Array = []
	if rule.has("all_of"):
		var raw_all: Variant = rule["all_of"]
		if raw_all is Array:
			parts.append_array(raw_all)
	if rule.has("stat"):
		parts.append(rule)
	return parts


func _rule_met(rule: Dictionary, stats: Dictionary) -> bool:
	var parts := _parts_of(rule)
	if parts.is_empty():
		return false
	for part: Variant in parts:
		var cond: Dictionary = part
		if not _condition_met(cond, stats):
			return false
	return true


func _rule_progress(rule: Dictionary, stats: Dictionary) -> float:
	var parts := _parts_of(rule)
	if parts.is_empty():
		return 0.0
	var result := 1.0
	for part: Variant in parts:
		var cond: Dictionary = part
		result = minf(result, _condition_progress(cond, stats))
	return clampf(result, 0.0, 1.0)


func _condition_met(cond: Dictionary, stats: Dictionary) -> bool:
	var stat: String = str(cond.get("stat", ""))
	if not stats.has(stat):
		return false
	var current: Variant = stats[stat]
	if str(cond.get("op", "")) == OP_EQUALS:
		return current == cond.get("value")
	return _as_float(current) >= _as_float(cond.get("value", 0.0))


func _condition_progress(cond: Dictionary, stats: Dictionary) -> float:
	var stat: String = str(cond.get("stat", ""))
	if not stats.has(stat):
		return 0.0
	var current: Variant = stats[stat]
	if str(cond.get("op", "")) == OP_EQUALS:
		return 1.0 if current == cond.get("value") else 0.0
	var target := _as_float(cond.get("value", 0.0))
	if target <= 0.0:
		return 1.0 if _as_float(current) >= target else 0.0
	return clampf(_as_float(current) / target, 0.0, 1.0)


func _as_float(value: Variant) -> float:
	if value is float or value is int:
		return float(value)
	if value is bool:
		return 1.0 if bool(value) else 0.0
	return 0.0
