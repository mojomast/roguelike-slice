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

## --- Art contract (docs/ASSET_CONTRACT.md) -------------------------------
## Sizes are logical pixels; the PNG is recommended at 2x. Only keys whose
## shape the contract fixes are listed; others are still checked for strips,
## alpha and tiling.
const CONTRACT_SIZES := {
	"player_ship": Vector2(64, 32),
	"player_ship_bank_up": Vector2(64, 32),
	"player_ship_bank_down": Vector2(64, 32),
	"player_ship_hero": Vector2(160, 80),
	"option": Vector2(22, 22),
	"shield": Vector2(68, 68),
	"enemy_dart": Vector2(44, 28),
	"enemy_weaver": Vector2(44, 44),
	"enemy_turret": Vector2(44, 40),
	"enemy_spinner": Vector2(60, 60),
	"boss_core_warden": Vector2(300, 220),
	"boss_core_warden_core": Vector2(53, 53),
	"capsule": Vector2(22, 22),
	"bullet_player": Vector2(30, 9),
	"bullet_missile": Vector2(22, 10),
	"bullet_enemy_round": Vector2(18, 18),
	"bullet_enemy_violet": Vector2(16, 16),
	"bullet_enemy_needle": Vector2(28, 9),
	"bullet_enemy_big": Vector2(34, 34),
	"bullet_enemy_curve": Vector2(14, 14),
	"hud_frame": Vector2(1920, 1080),
	"hud_power_bar": Vector2(768, 64),
	"hud_power_slot_lit": Vector2(128, 64),
	"hud_life_icon": Vector2(32, 32),
	"hud_boss_bar_frame": Vector2(1024, 48),
	"hud_boss_bar_fill": Vector2(64, 32),
	"card_common": Vector2(256, 384),
	"card_uncommon": Vector2(256, 384),
	"card_rare": Vector2(256, 384),
	"card_back": Vector2(256, 384),
}
## Keys every audition/style answers (contract checklist).
const CORE_KEYS: Array[String] = [
	"player_ship", "option",
	"enemy_dart", "enemy_weaver", "enemy_turret", "enemy_spinner",
	"boss_core_warden", "boss_core_warden_core", "capsule",
	"bullet_player", "bullet_missile", "bullet_enemy_round",
	"bullet_enemy_violet", "bullet_enemy_needle", "bullet_enemy_big",
	"bullet_enemy_curve",
]
## Background keys a plain style folder may use (the stage-default four).
const STYLE_BG_KEYS: Array[String] = [
	"bg_layer_0", "bg_layer_1", "bg_layer_2", "bg_layer_3",
]
## Checked when present, never reported missing.
const OPTIONAL_KEYS: Array[String] = ["bg_layer_3", "bg_layer_front"]
## Frame aspect may differ by this fraction before it is reported.
const ASPECT_TOLERANCE := 0.05
const BG_ASPECT := 16.0 / 9.0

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


## Gore batches warm up before RunController activates a level. Resolve their
## kit from its own art set even when the title or an audition is active.
static func blood_texture(key: String) -> Texture2D:
	var art := load("res://data/art/blood_flesh.tres") as SkinDef
	return art.lookup(key).get("texture") as Texture2D


static func lookup(key: String) -> Dictionary:
	if protagonist != null and protagonist.covers(key):
		var hero := protagonist.lookup(key)
		if not hero.is_empty():
			return hero
	var art := active_art()
	return art.lookup(key) if art else {}


## --- Skin validator -------------------------------------------------------
## Read-only report for an audition folder, an art set id or a SkinDef.
## `style` may be a style id ("neon_synthwave"), a folder path
## ("res://assets/auditions/neon_synthwave") or a ready SkinDef (tests).
## Never writes, imports or saves anything.
static func report(style: Variant) -> Dictionary:
	var label := ""
	if style is String:
		label = String(style)
	elif style is SkinDef:
		label = (style as SkinDef).id
	var out := _empty_report(label)
	var skin := _as_skin(style, out)
	if skin == null:
		out["errors"] = (out["problems"] as Array).size()
		return out
	out["style"] = skin.id
	var keys: Array[String] = []
	for key in CORE_KEYS:
		keys.append(key)
	for key in STYLE_BG_KEYS:
		keys.append(key)
	_run_checks(skin, keys, out)
	return out


## Like report(), but for data/levels/<id>.tres: checks the level's art set
## across its search dirs and records the folder every key resolved from.
static func report_level(level_id: String) -> Dictionary:
	var id := level_id.trim_suffix(".tres")
	var out := _empty_report(id)
	var level: LevelDef = null
	for res in ResourceDirectory.load_all("res://data/levels"):
		if res is LevelDef and String((res as LevelDef).id) == id:
			level = res as LevelDef
			break
	if level == null or level.art == null:
		_add_problem(out, "missing", "", "", "level '%s' has no art set" % id)
		out["errors"] = (out["problems"] as Array).size()
		return out
	out["style"] = "%s (%s)" % [id, level.art.id]
	var keys: Array[String] = []
	for key in CORE_KEYS:
		keys.append(key)
	for layer in level.backgrounds + level.boss_backgrounds:
		if layer != null and layer.key != "" and not keys.has(layer.key):
			keys.append(layer.key)
	if level.backgrounds.is_empty() and level.boss_backgrounds.is_empty():
		for key in STYLE_BG_KEYS:
			keys.append(key)
	_run_checks(level.art, keys, out)
	return out


static func _empty_report(label: String) -> Dictionary:
	var missing: Array = []
	var aspect: Array = []
	var strip: Array = []
	var alpha: Array = []
	var tiling: Array = []
	return {
		"style": label, "checked": 0, "errors": 0, "problems": [],
		"missing": missing, "missing_keys": missing,
		"aspect": aspect, "wrong_aspect": aspect,
		"strip": strip, "wrong_strip_width": strip,
		"alpha": alpha, "missing_alpha": alpha,
		"tiling": tiling, "non_tiling": tiling,
		"folders": {},
	}


static func _as_skin(style: Variant, out: Dictionary) -> SkinDef:
	if style is SkinDef:
		return style as SkinDef
	if not (style is String):
		_add_problem(out, "missing", "", "", "no style given")
		return null
	var id := String(style)
	for skin in all():
		if skin.id == id:
			return skin
	if DirAccess.dir_exists_absolute(id):
		return _folder_skin(id)
	for root in STYLE_ROOTS:
		var path := root.path_join(id)
		if DirAccess.dir_exists_absolute(path):
			return _folder_skin(path)
	_add_problem(out, "missing", "", id, "style not found")
	return null


static func _folder_skin(path: String) -> SkinDef:
	var manifest := path.path_join("skin.tres")
	if ResourceLoader.exists(manifest):
		var loaded: Resource = load(manifest)
		if loaded is SkinDef:
			return loaded as SkinDef
	var skin := SkinDef.new()
	skin.id = path.get_file()
	skin.display_name = skin.id.capitalize()
	skin.root_dir = path
	skin.fit_to_size = true
	if ResourceLoader.exists(FOLDER_KEY_MAP):
		var map: Resource = load(FOLDER_KEY_MAP)
		if map is ArtKeyMap:
			skin.key_map = map as ArtKeyMap
	return skin


static func _run_checks(skin: SkinDef, keys: Array[String], out: Dictionary) -> void:
	for key in keys:
		var entry := skin.lookup(key)
		if entry.is_empty():
			if not OPTIONAL_KEYS.has(key):
				_add_problem(out, "missing", key, "", "missing")
			continue
		var path := String(entry.get("path", ""))
		(out["folders"] as Dictionary)[key] = path.get_base_dir()
		out["checked"] = int(out["checked"]) + 1
		_check_image(key, entry, path, out)
	out["errors"] = (out["problems"] as Array).size()


static func _check_image(key: String, entry: Dictionary, path: String, out: Dictionary) -> void:
	var abs_path := ProjectSettings.globalize_path(path)
	if not FileAccess.file_exists(abs_path):
		_add_problem(out, "missing", key, path, "file not readable")
		return
	var img := Image.load_from_file(abs_path)
	if img == null or img.is_empty():
		_add_problem(out, "missing", key, path, "image failed to load")
		return
	var frames: int = maxi(1, int(entry.get("declared_frames", entry.get("frames", 1))))
	var width := img.get_width()
	var height := img.get_height()
	if frames > 1 and width % frames != 0:
		_add_problem(out, "strip", key, path,
			"strip frame width: %d px / %d frames is not whole" % [width, frames])
	var frame_w := float(width) / float(frames)
	var want := _expected_aspect(key, path)
	if want > 0.0 and height > 0:
		var got := frame_w / float(height)
		if absf(got - want) / want > ASPECT_TOLERANCE:
			_add_problem(out, "aspect", key, path,
				"aspect %.3f, contract %.3f" % [got, want])
	if not key.ends_with("_sky") and img.detect_alpha() == Image.ALPHA_NONE:
		_add_problem(out, "alpha", key, path, "missing alpha")
	if _is_background(key) and not _columns_match(img):
		_add_problem(out, "tiling", key, path, "left and right columns differ")


## Contract aspect for this key; 0 = not checked. Aliased files (art workers'
## own names reused for several game keys) are exempt because one file cannot
## match two logical shapes.
static func _expected_aspect(key: String, path: String) -> float:
	if _is_background(key):
		return BG_ASPECT
	if not CONTRACT_SIZES.has(key):
		return 0.0
	var stem := path.get_file().trim_suffix(".png")
	var strip := stem.rfind("_strip")
	if strip > 0 and stem.substr(strip + 6).is_valid_int():
		stem = stem.substr(0, strip)
	if stem.ends_with("_n"):
		stem = stem.trim_suffix("_n")
	if stem != key:
		return 0.0
	var size: Vector2 = CONTRACT_SIZES[key]
	return size.x / size.y if size.y > 0.0 else 0.0


static func _is_background(key: String) -> bool:
	return key.begins_with("bg_")


static func _columns_match(img: Image) -> bool:
	var width := img.get_width()
	if width < 2:
		return true
	for y in img.get_height():
		if not img.get_pixel(0, y).is_equal_approx(img.get_pixel(width - 1, y)):
			return false
	return true


static func _add_problem(out: Dictionary, category: String, key: String, path: String,
		problem: String) -> void:
	var item := {"key": key, "path": path, "problem": problem}
	(out["problems"] as Array).append(item)
	(out[category] as Array).append(item)
