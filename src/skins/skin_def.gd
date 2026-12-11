class_name SkinDef
extends Resource
## One art style. Resolves asset keys ("player_ship", "enemy_dart", ...) to
## textures inside `root_dir`, following docs/ASSET_CONTRACT.md:
##   <key>.png                 static sprite, faces right
##   <key>_strip<N>.png        N frames laid out horizontally
##   <key>_n.png / <key>_strip<N>_n.png   optional normal map
## Missing assets return null and callers draw placeholder art instead.

@export var id: String = "placeholder"
@export var display_name: String = "Placeholder"
## Folder holding the PNGs. Empty = placeholder art only.
@export_dir var root_dir: String = ""
## Art is authored at 2x the 1280x720 logical size, so draw at 0.5.
@export var pixel_scale: float = 0.5
@export var anim_fps: float = 12.0

var _cache: Dictionary = {}
var _files: PackedStringArray = PackedStringArray()
var _scanned := false


## Returns {texture: Texture2D, frames: int, frame_size: Vector2} or {} if absent.
func lookup(key: String) -> Dictionary:
	if root_dir == "":
		return {}
	if _cache.has(key):
		return _cache[key]
	var entry := _resolve(key)
	_cache[key] = entry
	return entry


func has_asset(key: String) -> bool:
	return not lookup(key).is_empty()


func clear_cache() -> void:
	_cache.clear()
	_scanned = false


func _resolve(key: String) -> Dictionary:
	_scan()
	var file := ""
	var frames := 1
	if _files.has(key + ".png"):
		file = key + ".png"
	else:
		for f in _files:
			if f.begins_with(key + "_strip") and f.ends_with(".png") and not f.ends_with("_n.png"):
				var n := f.trim_prefix(key + "_strip").trim_suffix(".png")
				if n.is_valid_int() and int(n) > 0:
					file = f
					frames = int(n)
					break
	if file == "":
		return {}
	var diffuse := load_png(root_dir.path_join(file))
	if diffuse == null:
		return {}
	var texture: Texture2D = diffuse
	var normal_file := file.trim_suffix(".png") + "_n.png"
	if _files.has(normal_file):
		var normal := load_png(root_dir.path_join(normal_file))
		if normal != null:
			var ct := CanvasTexture.new()
			ct.diffuse_texture = diffuse
			ct.normal_texture = normal
			texture = ct
	var size := Vector2(diffuse.get_width() / float(frames), diffuse.get_height())
	return {"texture": texture, "frames": frames, "frame_size": size}


func _scan() -> void:
	if _scanned:
		return
	_scanned = true
	_files = PackedStringArray()
	if not DirAccess.dir_exists_absolute(root_dir):
		return
	for f in DirAccess.get_files_at(root_dir):
		var name := f.trim_suffix(".import").trim_suffix(".remap")
		if name.ends_with(".png") and not _files.has(name):
			_files.append(name)


## Loads an imported PNG, or reads it straight from disk if it has not been
## imported yet (fresh audition folders while the game is running).
static func load_png(path: String) -> Texture2D:
	if ResourceLoader.exists(path):
		var res := load(path)
		if res is Texture2D:
			return res
	var abs_path := ProjectSettings.globalize_path(path)
	if not FileAccess.file_exists(abs_path):
		return null
	var img := Image.load_from_file(abs_path)
	if img == null or img.is_empty():
		return null
	return ImageTexture.create_from_image(img)
