class_name WeaponLibrary
extends RefCounted
## All WeaponDefs in data/weapons, by id.

const DIR := "res://data/weapons"

static var _by_id: Dictionary = {}


static func get_weapon(id: StringName) -> WeaponDef:
	if _by_id.is_empty():
		_by_id = ResourceDirectory.index_by_id(DIR)
	return _by_id.get(id)


static func ids() -> Array:
	if _by_id.is_empty():
		_by_id = ResourceDirectory.index_by_id(DIR)
	return _by_id.keys()
