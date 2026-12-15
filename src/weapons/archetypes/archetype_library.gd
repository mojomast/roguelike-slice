class_name ArchetypeLibrary
extends RefCounted
## Validated, deterministically ordered ArchetypeDef catalog.

const DEFAULT_DIR := "res://data/archetypes"

var _by_id: Dictionary = {}
var _order: Array[StringName] = []
var _errors := PackedStringArray()


static func load_dir(dir: String = DEFAULT_DIR) -> ArchetypeLibrary:
	var library := ArchetypeLibrary.new()
	for res in ResourceDirectory.load_all(dir):
		if res is ArchetypeDef:
			library.add(res as ArchetypeDef)
		else:
			library._errors.append("Not an ArchetypeDef: %s" % res.resource_path)
	library._validate_catalog()
	return library


func add(def: ArchetypeDef) -> bool:
	if def == null:
		_errors.append("Null ArchetypeDef")
		return false
	if _by_id.has(def.id):
		_errors.append("Duplicate archetype id: %s" % def.id)
		return false
	var issues := def.validate()
	if not issues.is_empty():
		_errors.append_array(issues)
		return false
	_by_id[def.id] = def
	_order.append(def.id)
	_order.sort_custom(func(a: StringName, b: StringName) -> bool: return String(a) < String(b))
	return true


func get_def(id: StringName) -> ArchetypeDef:
	return _by_id.get(id) as ArchetypeDef


func get_archetype(id: StringName) -> ArchetypeDef:
	return get_def(id)


func ids() -> Array[StringName]:
	return _order.duplicate()


func all() -> Array[ArchetypeDef]:
	var out: Array[ArchetypeDef] = []
	for id in _order:
		out.append(_by_id[id] as ArchetypeDef)
	return out


func size() -> int:
	return _order.size()


func validation_errors() -> PackedStringArray:
	return _errors.duplicate()


func are_compatible(first_id: StringName, second_id: StringName) -> bool:
	var first := get_def(first_id)
	var second := get_def(second_id)
	return first != null and second != null and first.is_compatible_with(second)


func compatibility_errors(first_id: StringName, second_id: StringName) -> PackedStringArray:
	var errors := PackedStringArray()
	var first := get_def(first_id)
	var second := get_def(second_id)
	if first == null:
		errors.append("Unknown archetype: %s" % first_id)
	if second == null:
		errors.append("Unknown archetype: %s" % second_id)
	if first != null and second != null and not first.is_compatible_with(second):
		errors.append("Incompatible archetypes: %s + %s" % [first_id, second_id])
	return errors


func _validate_catalog() -> void:
	for def in all():
		for entry in def.incompatible_with:
			if not ArchetypeDef.FAMILIES.has(entry) and not _by_id.has(entry):
				_errors.append("%s: unknown incompatible archetype %s" % [def.id, entry])
