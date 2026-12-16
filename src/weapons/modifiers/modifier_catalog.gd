class_name ModifierCatalog
extends RefCounted
## Validated, deterministically ordered Program B modifier catalog. Enforces
## family slot limits and symmetric incompatibilities with player-readable
## reasons, and maps legacy Weave layers onto families so old saves load.

const DEFAULT_DIR := "res://data/modifier_families"

## Every existing Weave layer maps onto exactly one Program B family.
const LAYER_FAMILY: Dictionary = {
	&"beam": &"delivery",
	&"burst": &"delivery",
	&"spread": &"delivery",
	&"orbit": &"delivery",
	&"mine": &"delivery",
	&"pierce": &"delivery",
	&"bounce": &"delivery",
	&"split": &"delivery",
	&"chain": &"delivery",
	&"fork": &"delivery",
	&"return": &"delivery",
	&"boomerang": &"movement",
	&"helix": &"movement",
	&"wave": &"movement",
	&"homing": &"movement",
	&"phase": &"movement",
	&"bleed": &"element",
	&"burn": &"element",
	&"freeze": &"element",
	&"poison": &"element",
	&"shock": &"element",
	&"void": &"element",
	&"explode": &"trigger",
	&"implode": &"trigger",
	&"leech": &"trigger",
	&"lightning": &"trigger",
	&"mark": &"trigger",
	&"nova": &"trigger",
	&"spawn": &"trigger",
	&"swarm": &"trigger",
}

var _families: Dictionary = {}
var _modifiers: Dictionary = {}
var _order: Array[StringName] = []
var _errors := PackedStringArray()


static func load_dir(dir: String = DEFAULT_DIR) -> ModifierCatalog:
	var catalog := ModifierCatalog.new()
	for res in ResourceDirectory.load_all(dir):
		if res is ModifierFamilyDef:
			catalog.add(res as ModifierFamilyDef)
		else:
			catalog._errors.append("Not a ModifierFamilyDef: %s" % res.resource_path)
	catalog._validate_catalog()
	return catalog


func add(def: ModifierFamilyDef) -> bool:
	if def == null:
		_errors.append("Null ModifierFamilyDef")
		return false
	if _families.has(def.family):
		_errors.append("Duplicate modifier family: %s" % def.family)
		return false
	var issues := def.validate()
	if not issues.is_empty():
		_errors.append_array(issues)
		return false
	_families[def.family] = def
	_order.append(def.family)
	_order.sort_custom(func(a: StringName, b: StringName) -> bool:
		return String(a) < String(b))
	for entry in def.modifiers:
		var id := StringName(String(entry.get("id", "")))
		_modifiers[id] = {
			"family": def.family,
			"def": def,
			"modifier": entry,
		}
	return true


func families() -> Array[ModifierFamilyDef]:
	var out: Array[ModifierFamilyDef] = []
	for family_id in _order:
		out.append(_families[family_id] as ModifierFamilyDef)
	return out


func family(family_id: StringName) -> ModifierFamilyDef:
	return _families.get(family_id) as ModifierFamilyDef


func ids() -> Array[StringName]:
	return _order.duplicate()


func modifier_ids() -> Array[StringName]:
	var out: Array[StringName] = []
	for family_id in _order:
		out.append_array((_families[family_id] as ModifierFamilyDef).modifier_ids())
	return out


func modifier(id: StringName) -> Dictionary:
	var info: Variant = _modifiers.get(id)
	if typeof(info) != TYPE_DICTIONARY:
		return {}
	var dict: Dictionary = info
	return dict["modifier"] as Dictionary


func modifiers_of(family_id: StringName) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var def := family(family_id)
	if def == null:
		return out
	for entry in def.modifiers:
		out.append(entry)
	return out


func family_of(id: StringName) -> StringName:
	var info: Variant = _modifiers.get(id)
	if typeof(info) != TYPE_DICTIONARY:
		return &""
	var dict: Dictionary = info
	var family_id: Variant = dict["family"]
	return StringName(String(family_id))


func validation_errors() -> PackedStringArray:
	return _errors.duplicate()


func can_add(current_ids: Array, new_id: StringName) -> Dictionary:
	var key := StringName(new_id)
	var info_raw: Variant = _modifiers.get(key)
	if typeof(info_raw) != TYPE_DICTIONARY:
		return {"ok": false, "reason": "Unknown modifier: %s." % String(key)}
	var info: Dictionary = info_raw
	var def := info["def"] as ModifierFamilyDef
	var entry := info["modifier"] as Dictionary
	var family_id := def.family
	var display := String(entry.get("display_name", String(key)))
	var current: Array[StringName] = []
	for raw: Variant in current_ids:
		var existing := StringName(String(raw))
		if _modifiers.has(existing):
			current.append(existing)
	for existing in current:
		if not _incompatible_with(key, existing):
			continue
		var other_entry := modifier(existing)
		var other_display := String(other_entry.get("display_name", String(existing)))
		var reason := String(entry.get("conflict_reason", ""))
		if reason.strip_edges().is_empty():
			reason = String(other_entry.get("conflict_reason", ""))
		if reason.strip_edges().is_empty():
			reason = "%s and %s cannot combine." % [display, other_display]
		return {
			"ok": false,
			"reason": "%s conflicts with %s: %s" % [display, other_display, reason],
		}
	var used := 0
	for existing in current:
		if family_of(existing) == family_id:
			used += 1
	var limit := def.effective_slot_limit()
	if used >= limit:
		var family_name := String(family_id).capitalize()
		return {
			"ok": false,
			"reason": "%s slots are full (%d/%d); %s cannot be added." % [
				family_name, used, limit, display,
			],
		}
	return {"ok": true, "reason": ""}


func compatible_with_archetype(def: ArchetypeDef, id: StringName) -> bool:
	if def == null:
		return false
	var key := StringName(id)
	if not _modifiers.has(key):
		return false
	var family_id := family_of(key)
	var entry := modifier(key)
	if def.incompatible_with.has(family_id) or def.incompatible_with.has(key):
		return false
	if _incompatible_list(entry).has(def.id) or _incompatible_list(entry).has(family_id):
		return false
	if not def.compatible_families.is_empty() and not def.compatible_families.has(family_id):
		return false
	return true


func map_layer(layer_id: StringName) -> StringName:
	var key := StringName(layer_id)
	if LAYER_FAMILY.has(key):
		var mapped: Variant = LAYER_FAMILY[key]
		return StringName(String(mapped))
	var mod := LayerLibrary.mod(key)
	if mod != null:
		for grant in mod.grants:
			var from_grant := map_layer(StringName(grant))
			if from_grant != &"":
				return from_grant
		return &""
	var layer := LayerLibrary.layer(key)
	if layer == null:
		return &""
	match layer.kind:
		LayerDef.Kind.ELEMENT:
			return &"element"
		LayerDef.Kind.TRIGGER:
			return &"trigger"
		LayerDef.Kind.BEHAVIOR:
			return &"delivery"
		_:
			return &"delivery"


func _incompatible_with(a: StringName, b: StringName) -> bool:
	var a_entry := modifier(a)
	var b_entry := modifier(b)
	return _incompatible_list(a_entry).has(b) or _incompatible_list(b_entry).has(a)


func _incompatible_list(entry: Dictionary) -> Array[StringName]:
	var out: Array[StringName] = []
	var raw_list: Variant = entry.get("incompatible_with", [])
	if typeof(raw_list) != TYPE_ARRAY:
		return out
	for raw: Variant in raw_list:
		out.append(StringName(String(raw)))
	return out


func _validate_catalog() -> void:
	for family_id in _order:
		var def := _families[family_id] as ModifierFamilyDef
		for entry in def.modifiers:
			var id := StringName(String(entry.get("id", "")))
			var reason := String(entry.get("conflict_reason", ""))
			for other in _incompatible_list(entry):
				var other_raw: Variant = _modifiers.get(other)
				if typeof(other_raw) != TYPE_DICTIONARY:
					_errors.append("%s: unknown incompatible modifier %s" % [id, other])
					continue
				var other_info: Dictionary = other_raw
				var other_entry := other_info["modifier"] as Dictionary
				if not _incompatible_list(other_entry).has(id):
					_errors.append("%s: incompatibility with %s is not symmetric" % [id, other])
				if reason.strip_edges().is_empty() and String(other_entry.get("conflict_reason", "")).strip_edges().is_empty():
					_errors.append("%s: incompatibility with %s needs a conflict_reason" % [id, other])
