class_name ArchetypeAdmission
extends RefCounted
## A content resource alone is never an executable offer. Catalog admission is
## granted only after the shared side/rail operations pass their contract checks.

const EVENT_OPS := [&"present", &"damage", &"region", &"heal", &"intercept", &"echo_projectile"]
const REQUEST_OPS := [&"projectile", &"view", &"construct", &"erase_construct",
	&"target_impulse", &"projectile_impulse", &"capture", &"hold", &"release"]

static var _library: ArchetypeLibrary


static func permits(id: StringName) -> bool:
	if not ArchetypeRuntimeCatalog.admitted(id):
		return false
	if _library == null:
		_library = ArchetypeLibrary.load_dir()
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
	var out: Array[StringName] = []
	for id in ArchetypeLibrary.load_dir().ids():
		if permits(id):
			out.append(id)
	return out
