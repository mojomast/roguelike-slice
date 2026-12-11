class_name ResourceDirectory
extends RefCounted
## Loads every .tres/.res in a folder in a stable (sorted) order. Uses
## ResourceLoader.list_directory so it also works in exported builds.
## Shared by every data-driven library (upgrades, enemies, VFX, skins...).


static func load_all(dir: String) -> Array[Resource]:
	var out: Array[Resource] = []
	if not DirAccess.dir_exists_absolute(dir):
		return out
	var files := Array(ResourceLoader.list_directory(dir))
	files.sort()
	for file: String in files:
		if file.ends_with(".tres") or file.ends_with(".res"):
			var res := load(dir.path_join(file))
			if res != null:
				out.append(res)
	return out


## id -> Resource for resources exposing an `id` property.
static func index_by_id(dir: String) -> Dictionary:
	var out := {}
	for res in load_all(dir):
		var id: Variant = res.get("id")
		if id == null or StringName(id) == &"":
			push_error("Resource without id: %s" % res.resource_path)
			continue
		if out.has(StringName(id)):
			push_error("Duplicate id %s in %s" % [id, dir])
			continue
		out[StringName(id)] = res
	return out
