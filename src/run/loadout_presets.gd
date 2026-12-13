class_name LoadoutPresets
extends RefCounted
## LOADOUT-1: named starting-loadout presets, saved in order and capped at
## MAX_PRESETS (the oldest preset is dropped first). A preset is a plain
## dictionary with the canonical shape:
##
##     {
##         "ship": StringName,           # carried through as-is
##         "weapon": StringName,         # primary weapon id
##         "options": int,               # 0..MAX_OPTIONS
##         "modifiers": Array[StringName],
##     }
##
## The class is standalone: it never reads game data. apply() validates the
## weapon and modifier ids against the Arrays the caller passes in, so the
## owner of the run decides which ids exist. Unknown ids are dropped from the
## applied loadout and listed under "dropped" as:
##
##     "dropped": {"weapon": String, "modifiers": Array[String]}
##
## apply() also returns "found", false when the name is unknown. No RNG, no
## clock and no Node tree are involved, so the class is headless-safe.

const MAX_PRESETS := 12
const MAX_OPTIONS := 8
const VERSION := 1
const DEFAULT_SHIP := &"standard"

## Preset name -> normalized loadout dictionary.
var _presets: Dictionary = {}
## Preset names in save order, oldest first.
var _order: Array[String] = []


## Saves or replaces a preset. An empty name is ignored. Replacing keeps the
## preset's original position; adding past MAX_PRESETS drops the oldest.
func save_preset(preset_name: String, loadout: Dictionary) -> void:
	var clean_name := preset_name.strip_edges()
	if clean_name.is_empty():
		return
	_presets[clean_name] = _normalize(loadout)
	if _order.has(clean_name):
		return
	_order.append(clean_name)
	while _order.size() > MAX_PRESETS:
		var oldest: String = _order[0]
		_order.pop_front()
		_presets.erase(oldest)


## Preset names in save order, oldest first. A copy, so callers cannot mutate
## the internal order.
func presets() -> Array[String]:
	var out: Array[String] = []
	out.append_array(_order)
	return out


## Resolves a preset against the caller's known ids. Unknown weapon/modifier
## ids are dropped and listed under "dropped"; a missing preset returns an
## empty loadout with "found": false.
func apply(preset_name: String, known_weapons: Array, known_modifiers: Array) -> Dictionary:
	var clean_name := preset_name.strip_edges()
	if not _presets.has(clean_name):
		return _empty_loadout()
	var stored: Dictionary = _presets[clean_name] as Dictionary
	var known_guns := _known_ids(known_weapons)
	var known_mods := _known_ids(known_modifiers)

	var weapon := _as_id(stored.get("weapon"))
	var dropped_weapon := ""
	if weapon != &"" and not known_guns.has(String(weapon)):
		dropped_weapon = String(weapon)
		weapon = &""

	var kept_modifiers: Array[StringName] = []
	var dropped_modifiers: Array[String] = []
	var raw_modifiers: Variant = stored.get("modifiers", [])
	if raw_modifiers is Array:
		for item: Variant in (raw_modifiers as Array):
			var id := _as_id(item)
			if id == &"":
				continue
			if known_mods.has(String(id)):
				kept_modifiers.append(id)
			else:
				dropped_modifiers.append(String(id))

	return {
		"ship": _as_id(stored.get("ship"), DEFAULT_SHIP),
		"weapon": weapon,
		"options": _as_int(stored.get("options"), 0),
		"modifiers": kept_modifiers,
		"dropped": {"weapon": dropped_weapon, "modifiers": dropped_modifiers},
		"found": true,
	}


## Renames a preset in place, keeping its save order. False when the old name
## is missing, the new name is empty, or the new name is already taken.
func rename(old_name: String, new_name: String) -> bool:
	var old_clean := old_name.strip_edges()
	var new_clean := new_name.strip_edges()
	if not _presets.has(old_clean) or new_clean.is_empty():
		return false
	if old_clean == new_clean:
		return true
	if _presets.has(new_clean):
		return false
	var stored: Dictionary = _presets[old_clean] as Dictionary
	_presets.erase(old_clean)
	_presets[new_clean] = stored
	var index := _order.find(old_clean)
	if index >= 0:
		_order[index] = new_clean
	return true


func delete(preset_name: String) -> void:
	var clean_name := preset_name.strip_edges()
	if not _presets.has(clean_name):
		return
	_presets.erase(clean_name)
	var index := _order.find(clean_name)
	if index >= 0:
		_order.remove_at(index)


## Serialises every preset in save order. Strings are used for ids so the
## result survives JSON unchanged.
func to_dict() -> Dictionary:
	var entries: Array[Dictionary] = []
	for preset_name: String in _order:
		var stored: Dictionary = _presets[preset_name] as Dictionary
		var modifiers: Array[String] = []
		var raw_modifiers: Variant = stored.get("modifiers", [])
		if raw_modifiers is Array:
			for item: Variant in (raw_modifiers as Array):
				var id := _as_id(item)
				if id != &"":
					modifiers.append(String(id))
		entries.append({
			"name": preset_name,
			"ship": String(_as_id(stored.get("ship"), DEFAULT_SHIP)),
			"weapon": String(_as_id(stored.get("weapon"))),
			"options": _as_int(stored.get("options"), 0),
			"modifiers": modifiers,
		})
	return {"version": VERSION, "presets": entries}


## Replaces the presets from parsed data. Returns false and leaves the current
## presets untouched for malformed data: a non-dictionary, an unknown version,
## a non-array "presets", or any entry with a bad name or field type.
func from_dict(data: Variant) -> bool:
	if not data is Dictionary:
		return false
	var source: Dictionary = data as Dictionary
	if _as_int(source.get("version"), -1) != VERSION:
		return false
	var raw_entries: Variant = source.get("presets")
	if not raw_entries is Array:
		return false

	var next: Dictionary = {}
	var next_order: Array[String] = []
	for entry_any: Variant in (raw_entries as Array):
		if not entry_any is Dictionary:
			return false
		var entry: Dictionary = entry_any as Dictionary
		var preset_name := _name_of(entry.get("name"))
		if preset_name.is_empty():
			return false
		if not _valid_id_field(entry, "ship") or not _valid_id_field(entry, "weapon"):
			return false
		if entry.has("options") and not _is_number(entry.get("options")):
			return false
		if entry.has("modifiers") and not _valid_modifier_list(entry.get("modifiers")):
			return false
		next[preset_name] = _normalize(entry)
		if not next_order.has(preset_name):
			next_order.append(preset_name)
		while next_order.size() > MAX_PRESETS:
			var oldest: String = next_order[0]
			next_order.pop_front()
			next.erase(oldest)

	_presets = next
	_order = next_order
	return true


func _empty_loadout() -> Dictionary:
	var modifiers: Array[StringName] = []
	var dropped_modifiers: Array[String] = []
	return {
		"ship": DEFAULT_SHIP,
		"weapon": &"",
		"options": 0,
		"modifiers": modifiers,
		"dropped": {"weapon": "", "modifiers": dropped_modifiers},
		"found": false,
	}


static func _normalize(loadout: Dictionary) -> Dictionary:
	var modifiers: Array[StringName] = []
	var raw_modifiers: Variant = loadout.get("modifiers", [])
	if raw_modifiers is Array:
		for item: Variant in (raw_modifiers as Array):
			var id := _as_id(item)
			if id != &"" and not modifiers.has(id):
				modifiers.append(id)
	return {
		"ship": _as_id(loadout.get("ship"), DEFAULT_SHIP),
		"weapon": _as_id(loadout.get("weapon")),
		"options": clampi(_as_int(loadout.get("options"), 0), 0, MAX_OPTIONS),
		"modifiers": modifiers,
	}


static func _known_ids(ids: Array) -> Dictionary:
	var known: Dictionary = {}
	for item: Variant in ids:
		var id := _as_id(item)
		if id != &"":
			known[String(id)] = true
	return known


static func _valid_id_field(entry: Dictionary, key: String) -> bool:
	if not entry.has(key):
		return true
	var value: Variant = entry[key]
	return value is String or value is StringName


static func _valid_modifier_list(value: Variant) -> bool:
	if not value is Array:
		return false
	for item: Variant in (value as Array):
		if not (item is String or item is StringName):
			return false
	return true


static func _is_number(value: Variant) -> bool:
	return value is int or value is float


static func _name_of(value: Variant) -> String:
	if value is String:
		return String(value).strip_edges()
	if value is StringName:
		return String(value).strip_edges()
	return ""


static func _as_id(value: Variant, fallback: StringName = &"") -> StringName:
	if value is StringName:
		return StringName(value)
	if value is String:
		return StringName(value)
	return fallback


static func _as_int(value: Variant, fallback: int) -> int:
	if value is int:
		return int(value)
	if value is float:
		return int(value)
	return fallback
