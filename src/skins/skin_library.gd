class_name SkinLibrary
extends RefCounted
## Knows every art set and resolves asset keys for the active level.
##
## Lookup order for a key:
##   1. the protagonist set (the hero ship is the same in every level),
##   2. the active style: "level" (default) follows the current LevelDef's
##      art set; F3/F4 or --skin=<id> picks another style to audition,
##   3. nothing -> callers draw placeholder art.
##
## Styles come from data/skins/ and data/art/ (.tres art sets), then every
## folder under the style roots (one folder = one style, named after the
## folder; an optional skin.tres inside overrides the defaults, otherwise the
## shared audition key map translates the art workers' file names).

const LEVEL_STYLE := "level"
const STYLE_ROOTS: Array[String] = ["res://assets/skins", "res://assets/auditions"]
const DATA_DIRS: Array[String] = ["res://data/skins", "res://data/art"]
const FOLDER_KEY_MAP := "res://data/art/audition_keys.tres"

static var level_art: SkinDef
static var protagonist: SkinDef
static var _skins: Array[SkinDef] = []
static var _current := 0


static func rescan() -> void:
	var keep_id := current().id if not _skins.is_empty() else LEVEL_STYLE
	_skins.clear()
	var level := SkinDef.new()
	level.id = LEVEL_STYLE
	level.display_name = "Level art"
	_skins.append(level)
	_skins.append(SkinDef.new())
	var folder_map: ArtKeyMap = load(FOLDER_KEY_MAP) if ResourceLoader.exists(FOLDER_KEY_MAP) else null
	for dir in DATA_DIRS:
		for res in ResourceDirectory.load_all(dir):
			if res is SkinDef and res.only_keys.is_empty():
				_add(res)
	for root in STYLE_ROOTS:
		if not DirAccess.dir_exists_absolute(root):
			continue
		var dirs := Array(DirAccess.get_directories_at(root))
		dirs.sort()
		for d: String in dirs:
			if d.begins_with("_") or d.begins_with("."):
				continue
			var path := root.path_join(d)
			var manifest := path.path_join("skin.tres")
			var skin: SkinDef
			if ResourceLoader.exists(manifest):
				skin = load(manifest)
			else:
				skin = SkinDef.new()
				skin.id = d
				skin.display_name = d.capitalize()
				skin.key_map = folder_map
				skin.fit_to_size = true
			if not skin.has_folders():
				skin.root_dir = path
			_add(skin)
	_current = 0
	select(keep_id)


static func _add(skin: SkinDef) -> void:
	for s in _skins:
		if s.id == skin.id:
			return
	_skins.append(skin)


## Called by LevelLibrary when a level becomes active.
static func set_level_art(art: SkinDef, hero: SkinDef) -> void:
	level_art = art
	protagonist = hero
	for s: SkinDef in [art, hero]:
		if s:
			s.clear_cache()


static func all() -> Array[SkinDef]:
	if _skins.is_empty():
		rescan()
	return _skins


## The selected style entry (may be the "level" pseudo-style).
static func current() -> SkinDef:
	if _skins.is_empty():
		rescan()
	return _skins[_current]


## The art set lookups actually use (null = placeholders only).
static func active_art() -> SkinDef:
	var cur := current()
	return level_art if cur.id == LEVEL_STYLE else cur


static func active_name() -> String:
	var art := active_art()
	if current().id == LEVEL_STYLE:
		return "Level art: %s" % (art.display_name if art else "placeholder")
	return art.display_name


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
	if protagonist != null and protagonist.covers(key):
		var hero := protagonist.lookup(key)
		if not hero.is_empty():
			return hero
	var art := active_art()
	return art.lookup(key) if art else {}
