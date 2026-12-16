class_name ArchetypeAdmission
extends RefCounted
## A content resource alone is never an executable offer. Catalog admission is
## granted only after the shared side/rail operations pass their contract checks.

const EVENT_OPS := [&"present", &"damage", &"region", &"heal", &"intercept", &"echo_projectile"]
const REQUEST_OPS := [&"projectile", &"view", &"construct", &"erase_construct",
	&"target_impulse", &"projectile_impulse", &"capture", &"hold", &"release"]

static var _library: ArchetypeLibrary
static var _admitted: Array[StringName] = []


static func permits(id: StringName) -> bool:
	_load_catalog()
	return _admitted.has(id)


static func definition(id: StringName) -> ArchetypeDef:
	return _library.get_def(id) if permits(id) else null


static func _load_catalog() -> void:
	if _library == null:
		_library = ArchetypeLibrary.load_dir()
		for id in _library.ids():
			if ArchetypeRuntimeCatalog.admitted(id) and _valid(id):
				_admitted.append(id)


static func _valid(id: StringName) -> bool:
	var definition := _library.get_def(id)
	if definition == null or not definition.validate().is_empty():
		return false
	var spec := ArchetypeRuntimeCatalog.spec(id)
	var events := spec.get("events", {}) as Dictionary
	if events.is_empty():
		return false
	for route: Dictionary in events.values():
		if not EVENT_OPS.has(StringName(route.get("op", &""))):
			return false
	var requests := spec.get("requests", {}) as Dictionary
	for route: Dictionary in requests.values():
		if not REQUEST_OPS.has(StringName(route.get("op", &""))):
			return false
	return true


static func ids() -> Array[StringName]:
	_load_catalog()
	return _admitted.duplicate()
