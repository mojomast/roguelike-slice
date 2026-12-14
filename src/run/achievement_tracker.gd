class_name AchievementTracker
extends RefCounted

const DEFAULT_PATH := "user://achievements.cfg"
const TEST_PATH := "user://achievements_under_test.cfg"
const SECTION := "achievements"
const UNLOCKED_KEY := "unlocked"

static var default_path: String = _initial_path()

var path: String = DEFAULT_PATH
var read_only := false

var _rule_table: Array = []
var _rules := AchievementRules.new()


static func _initial_path() -> String:
	for arg in OS.get_cmdline_args():
		if arg.ends_with("gut_cmdln.gd"):
			return TEST_PATH
	return DEFAULT_PATH


func _init(p_path: String = "", rule_table: Array = []) -> void:
	path = default_path if p_path.is_empty() else p_path
	_rule_table = AchievementDefs.RULES if rule_table.is_empty() else rule_table.duplicate(true)
	_rules.define(_rule_table)
	self.load()


func evaluate(stats: Dictionary) -> Array:
	if read_only:
		return []
	var view := stats.duplicate()
	if not view.has("deaths") and view.has("lives_lost"):
		view["deaths"] = view["lives_lost"]
	if not view.has("relic_count") and view.has("relics"):
		view["relic_count"] = _relic_count(view["relics"])
	var newly: Array = _rules.evaluate(view)
	if not newly.is_empty():
		save()
	return newly


func unlocked_ids() -> Array:
	return _rules.unlocked()


func load() -> Error:
	_rules.define(_rule_table)
	var cfg := ConfigFile.new()
	var err := cfg.load(path)
	if err != OK:
		return err
	var saved: Variant = cfg.get_value(SECTION, UNLOCKED_KEY, PackedStringArray())
	var ids: Array = []
	if saved is PackedStringArray or saved is Array:
		for raw: Variant in saved:
			ids.append(str(raw))
	_rules.from_dict({"rules": _rule_table, "unlocked": ids})
	return OK


func save() -> Error:
	if read_only:
		return ERR_UNAVAILABLE
	var cfg := ConfigFile.new()
	var ids := PackedStringArray()
	for id: Variant in _rules.unlocked():
		ids.append(str(id))
	cfg.set_value(SECTION, UNLOCKED_KEY, ids)
	return cfg.save(path)


static func _relic_count(value: Variant) -> int:
	if value is Array:
		return (value as Array).size()
	if value is PackedStringArray:
		return (value as PackedStringArray).size()
	if not value is String and not value is StringName:
		return 0
	var text := String(value).strip_edges()
	if text.is_empty():
		return 0
	var count := 0
	for name in text.split(","):
		if not name.strip_edges().is_empty():
			count += 1
	return count
