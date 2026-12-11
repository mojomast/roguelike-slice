class_name SkinLibrary
extends RefCounted
## Knows every available art style and which one is active.
## Sources, in order: the built-in placeholder, data/skins/*.tres, then every
## folder under the style roots (each folder is one style; an optional
## skin.tres inside overrides the defaults).

const STYLE_ROOTS: Array[String] = ["res://assets/skins", "res://assets/auditions"]
const DATA_DIR := "res://data/skins"

static var _skins: Array[SkinDef] = []
static var _current := 0


static func rescan() -> void:
	var keep_id := current().id if not _skins.is_empty() else "placeholder"
	_skins.clear()
	var placeholder := SkinDef.new()
	_skins.append(placeholder)
	for res in ResourceDirectory.load_all(DATA_DIR):
		if res is SkinDef:
			_add(res)
	for root in STYLE_ROOTS:
		if not DirAccess.dir_exists_absolute(root):
			continue
		var dirs := Array(DirAccess.get_directories_at(root))
		dirs.sort()
		for d: String in dirs:
			var path := root.path_join(d)
			var manifest := path.path_join("skin.tres")
			var skin: SkinDef
			if ResourceLoader.exists(manifest):
				skin = load(manifest)
			else:
				skin = SkinDef.new()
				skin.id = d
				skin.display_name = d.capitalize()
			if skin.root_dir == "":
				skin.root_dir = path
			_add(skin)
	_current = 0
	select(keep_id)


static func _add(skin: SkinDef) -> void:
	for s in _skins:
		if s.id == skin.id:
			return
	_skins.append(skin)


static func all() -> Array[SkinDef]:
	if _skins.is_empty():
		rescan()
	return _skins


static func current() -> SkinDef:
	if _skins.is_empty():
		rescan()
	return _skins[_current]


static func ids() -> PackedStringArray:
	var out := PackedStringArray()
	for s in all():
		out.append(s.id)
	return out


## Returns true if the id exists. Unknown ids leave the current skin alone.
static func select(id: String) -> bool:
	var list := all()
	for i in list.size():
		if list[i].id == id:
			_current = i
			return true
	return false


static func cycle(direction: int) -> SkinDef:
	var list := all()
	_current = posmod(_current + direction, list.size())
	return list[_current]


static func lookup(key: String) -> Dictionary:
	return current().lookup(key)
