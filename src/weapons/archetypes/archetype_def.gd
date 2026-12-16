class_name ArchetypeDef
extends Resource
## Authored identity and compatibility contract for one gameplay archetype.
## Behaviour implementations consume this data; this resource does not run logic.

enum Affinity {
	NONE,
	USES,
	TRANSFORMS,
}

const FAMILY_DELIVERY: StringName = &"delivery"
const FAMILY_MOVEMENT: StringName = &"movement"
const FAMILY_ELEMENT: StringName = &"element"
const FAMILY_TRIGGER: StringName = &"trigger"
const FAMILY_TRANSFORMATION: StringName = &"transformation"
const FAMILIES: Array[StringName] = [
	FAMILY_DELIVERY,
	FAMILY_MOVEMENT,
	FAMILY_ELEMENT,
	FAMILY_TRIGGER,
	FAMILY_TRANSFORMATION,
]
const MIN_EVOLUTIONS := 2

@export var id: StringName = &""
@export var display_name: String = ""
@export_multiline var mechanic_summary: String = ""
@export_multiline var positioning_incentive: String = ""
@export_multiline var weakness: String = ""
@export_multiline var skill_opportunity: String = ""
@export var element: StringName = &""
@export var delivery: StringName = &""
## Presentation keys are intentionally allowed to name future art and audio.
@export var silhouette_key: StringName = &""
@export var audio_recipe: StringName = &""
@export var charge_affinity: Affinity = Affinity.NONE
@export var reflect_affinity: Affinity = Affinity.NONE
@export var compatible_families: Array[StringName] = []
## Archetype ids and/or family names that cannot combine with this archetype.
@export var incompatible_with: Array[StringName] = []
## Each row has id, name, requires, effect_summary and params keys.
@export var evolutions: Array[Dictionary] = []


func validate() -> PackedStringArray:
	var errors := PackedStringArray()
	for pair in [
		["id", String(id)],
		["display_name", display_name],
		["mechanic_summary", mechanic_summary],
		["positioning_incentive", positioning_incentive],
		["weakness", weakness],
		["skill_opportunity", skill_opportunity],
		["element", String(element)],
		["delivery", String(delivery)],
		["silhouette_key", String(silhouette_key)],
		["audio_recipe", String(audio_recipe)],
	]:
		if String(pair[1]).strip_edges().is_empty():
			errors.append("%s: %s is required" % [id, pair[0]])
	for family in compatible_families:
		if not FAMILIES.has(family):
			errors.append("%s: unknown compatible family %s" % [id, family])
	for entry in incompatible_with:
		if entry == &"":
			errors.append("%s: empty incompatibility" % id)
		elif entry == id:
			errors.append("%s: cannot be incompatible with itself" % id)
		elif FAMILIES.has(entry) and compatible_families.has(entry):
			errors.append("%s: family %s is both compatible and incompatible" % [id, entry])
	if evolutions.size() < MIN_EVOLUTIONS:
		errors.append("%s: needs at least %d evolutions" % [id, MIN_EVOLUTIONS])
	var evolution_ids: Array[StringName] = []
	for evolution in evolutions:
		_validate_evolution(evolution, evolution_ids, errors)
	return errors


func is_compatible_with(other: ArchetypeDef) -> bool:
	if other == null or other == self:
		return other == self
	return not _conflicts_with(other) and not other._conflicts_with(self)


func evolution(evolution_id: StringName) -> Dictionary:
	for row in evolutions:
		if StringName(row.get("id", &"")) == evolution_id:
			return row.duplicate(true)
	return {}


func _conflicts_with(other: ArchetypeDef) -> bool:
	for entry in incompatible_with:
		if entry == other.id:
			return true
		if FAMILIES.has(entry) and other.compatible_families.has(entry):
			return true
	return false


func _validate_evolution(evolution: Dictionary, seen: Array[StringName], errors: PackedStringArray) -> void:
	for key in ["id", "name", "requires", "effect_summary", "params"]:
		if not evolution.has(key):
			errors.append("%s: evolution is missing %s" % [id, key])
	var evolution_id := StringName(String(evolution.get("id", "")))
	if evolution_id == &"":
		errors.append("%s: evolution id is required" % id)
	elif seen.has(evolution_id):
		errors.append("%s: duplicate evolution %s" % [id, evolution_id])
	else:
		seen.append(evolution_id)
	if String(evolution.get("name", "")).strip_edges().is_empty():
		errors.append("%s: evolution %s needs a name" % [id, evolution_id])
	if String(evolution.get("effect_summary", "")).strip_edges().is_empty():
		errors.append("%s: evolution %s needs an effect_summary" % [id, evolution_id])
	if typeof(evolution.get("params")) != TYPE_DICTIONARY:
		errors.append("%s: evolution %s params must be a Dictionary" % [id, evolution_id])
