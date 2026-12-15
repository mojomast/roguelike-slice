class_name ModifierFamilyDef
extends Resource
## One Program B modifier family. data/modifier_families/<family>.tres.
## The family owns a slot limit per weapon and lists its modifiers. Each
## modifier carries player-facing text plus audio and visual keys so the
## catalog stays data-driven.

const DEFAULT_SLOT_LIMITS: Dictionary = {
	&"delivery": 1,
	&"movement": 1,
	&"element": 2,
	&"trigger": 2,
	&"transformation": 1,
}

## One of ArchetypeDef.FAMILIES.
@export var family: StringName = &""
## Maximum modifiers from this family on one weapon. <= 0 uses the family default.
@export var slot_limit: int = 0
## Each row: id, display_name, summary, audio_accent, visual_key,
## incompatible_with (Array[StringName]) and conflict_reason.
@export var modifiers: Array[Dictionary] = []


static func default_slot_limit(family_id: StringName) -> int:
	return int(DEFAULT_SLOT_LIMITS.get(family_id, 1))


func effective_slot_limit() -> int:
	if slot_limit > 0:
		return slot_limit
	return default_slot_limit(family)


func modifier(id: StringName) -> Dictionary:
	for entry in modifiers:
		if StringName(String(entry.get("id", ""))) == id:
			return entry
	return {}


func modifier_ids() -> Array[StringName]:
	var out: Array[StringName] = []
	for entry in modifiers:
		var id := StringName(String(entry.get("id", "")))
		if id != &"":
			out.append(id)
	return out


func validate() -> PackedStringArray:
	var errors := PackedStringArray()
	if not ArchetypeDef.FAMILIES.has(family):
		errors.append("%s: unknown modifier family" % family)
	if effective_slot_limit() < 1:
		errors.append("%s: slot_limit must be at least 1" % family)
	var seen: Array[StringName] = []
	for entry in modifiers:
		for key in ["id", "display_name", "summary", "audio_accent", "visual_key",
				"incompatible_with", "conflict_reason"]:
			if not entry.has(key):
				errors.append("%s: modifier is missing %s" % [family, key])
		var id := StringName(String(entry.get("id", "")))
		if id == &"":
			errors.append("%s: modifier id is required" % family)
			continue
		if seen.has(id):
			errors.append("%s: duplicate modifier %s" % [family, id])
		seen.append(id)
		for text_key in ["display_name", "summary", "audio_accent", "visual_key"]:
			if String(entry.get(text_key, "")).strip_edges().is_empty():
				errors.append("%s/%s: %s is required" % [family, id, text_key])
		if not entry.has("incompatible_with"):
			continue
		var incompatible: Variant = entry.get("incompatible_with", [])
		if typeof(incompatible) != TYPE_ARRAY:
			errors.append("%s/%s: incompatible_with must be an Array" % [family, id])
			continue
		for raw: Variant in incompatible:
			var other := StringName(String(raw))
			if other == &"":
				errors.append("%s/%s: empty incompatibility" % [family, id])
			elif other == id:
				errors.append("%s/%s: cannot be incompatible with itself" % [family, id])
			elif String(entry.get("conflict_reason", "")).strip_edges().is_empty():
				errors.append("%s/%s: incompatible_with needs a conflict_reason" % [family, id])
	return errors
