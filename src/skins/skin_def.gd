class_name SkinDef
extends Resource
## One art set. Resolves asset keys ("player_ship", "enemy_dart", ...) to
## textures by searching its folders, following docs/ASSET_CONTRACT.md:
##   <key>.png                 static sprite, faces right
##   <key>_strip<N>.png        N frames laid out horizontally
##   <key>_n.png / <key>_strip<N>_n.png   optional normal map
## Folders are searched recursively and in order; the folder layout inside is
## up to the art workers. Keys this set can't resolve go to `fallback` (e.g.
## the level 1 set falls back to the neon audition set, which has its own
## file names, key map and scales). Missing everywhere returns {} and callers
## draw placeholder art instead.

const MAX_DEPTH := 4

@export var id: String = "placeholder"
@export var display_name: String = "Placeholder"
## Single art folder (style folders found by SkinLibrary). Searched first.
@export_dir var root_dir: String = ""
## Further folders searched in order; the first file with a matching name wins.
@export var search_dirs: PackedStringArray = PackedStringArray()
## Optional alias table for art sets that use their own file names.
@export var key_map: ArtKeyMap
## If non-empty, this set only answers these keys (the protagonist set).
@export var only_keys: PackedStringArray = PackedStringArray()
## Draw art fitted inside the sprite's logical size (keeps aspect), so styles
## rendered at different resolutions all line up with the hitboxes.
@export var fit_to_size: bool = false
## Extra scale when fitting; art usually has transparent margins.
@export var fit_scale: float = 1.0
## Per-key multiplier on fit_scale (game key -> float), e.g. a boss whose
## art already fills its frame.
@export var key_scales: Dictionary = {}
## Art is authored at 2x the 1280x720 logical size, so draw at 0.5.
@export var pixel_scale: float = 0.5
@export var anim_fps: float = 12.0
## Texture filtering applied when drawing sprites and backdrops from this art set.
@export var texture_filter: CanvasItem.TextureFilter = CanvasItem.TEXTURE_FILTER_LINEAR
## Art set asked for keys this one has no file for (its only_keys still apply).
@export var fallback: SkinDef

var _cache: Dictionary = {}
## file name ("player_ship.png") -> res:// path, first folder wins.
var _files: Dictionary = {}
var _scanned := false


## Returns {texture, frames, frame_size, loop, flash_frame, fit, fit_scale,
## pixel_scale, fps, texture_filter, path} or {} if absent. `loop` frames make
## one pose; SkinnedSprite.frame_at() picks the frame to draw.
func lookup(key: String) -> Dictionary:
	if not covers(key) or not has_folders():
		return {}
	if _cache.has(key):
		return _cache[key]
	var entry := _resolve(key)
	if entry.is_empty() and fallback != null:
		entry = fallback.lookup(key)
	_cache[key] = entry
	return entry


func covers(key: String) -> bool:
	return only_keys.is_empty() or only_keys.has(key)


func has_folders() -> bool:
	return root_dir != "" or not search_dirs.is_empty() or (fallback != null and fallback.has_folders())


func has_asset(key: String) -> bool:
	return not lookup(key).is_empty()


## Folders in search order, then the fallback set's.
func folders() -> PackedStringArray:
	var out := own_folders()
	if fallback != null:
		for dir in fallback.folders():
			if not out.has(dir):
				out.append(dir)
	return out


func own_folders() -> PackedStringArray:
	var out := PackedStringArray()
	if root_dir != "":
		out.append(root_dir)
	out.append_array(search_dirs)
	return out


## Number of PNGs visible in this set's own folders (0 = nothing landed yet).
func file_count() -> int:
	_scan()
	return _files.size()


func clear_cache() -> void:
	_cache.clear()
	_files.clear()
	_scanned = false
	if fallback != null:
		fallback.clear_cache()


func _resolve(key: String) -> Dictionary:
	_scan()
	var stems: PackedStringArray = key_map.candidates(key) if key_map else PackedStringArray([key])
	for stem in stems:
		var entry := _resolve_stem(stem)
		if not entry.is_empty():
			entry.fit_scale = fit_scale * float(key_scales.get(key, 1.0))
			return entry
	return {}


func _resolve_stem(stem: String) -> Dictionary:
	var file := ""
	var frames := 1
	if _files.has(stem + ".png"):
		file = stem + ".png"
		frames = key_map.frames_for(stem) if key_map else 1
	else:
		var names: Array = _files.keys()
		names.sort()
		for f: String in names:
			if f.begins_with(stem + "_strip") and not f.ends_with("_n.png"):
				var n := f.trim_prefix(stem + "_strip").trim_suffix(".png")
				if n.is_valid_int() and int(n) > 0:
					file = f
					frames = int(n)
					break
	if file == "":
		return {}
	var path: String = _files[file]
	var diffuse := load_png(path)
	if diffuse == null:
		return {}
	var texture: Texture2D = diffuse
	var normal_file := file.trim_suffix(".png") + "_n.png"
	if _files.has(normal_file):
		var normal := load_png(_files[normal_file])
		if normal != null:
			var ct := CanvasTexture.new()
			ct.diffuse_texture = diffuse
			ct.normal_texture = normal
			texture = ct
	# frame_counts describes strips (level 1's enemy_gunship.png is 3 frames).
	# A later art set can ship the same stem as one picture. Slicing that
	# picture by a count that does not divide its width draws a fractional
	# sliver, which is how Cel Shock's weaver and spinner vanished. The
	# declared count stays on the entry so the skin report still flags it.
	var declared_frames := frames
	if frames > 1 and diffuse.get_width() % frames != 0:
		frames = 1
	var size := Vector2(diffuse.get_width() / float(frames), diffuse.get_height())
	var loop := key_map.loop_for(stem, frames) if key_map else frames
	var flash := key_map.flash_frame_for(stem, frames) if key_map else -1
	return {"texture": texture, "frames": frames, "declared_frames": declared_frames, "frame_size": size, "loop": loop, "flash_frame": flash,
		"fit": fit_to_size, "fit_scale": fit_scale, "pixel_scale": pixel_scale, "fps": anim_fps,
		"texture_filter": texture_filter, "path": path}


func _scan() -> void:
	if _scanned:
		return
	_scanned = true
	_files.clear()
	for dir in own_folders():
		_scan_dir(dir, 0)


func _scan_dir(dir: String, depth: int) -> void:
	if depth > MAX_DEPTH or not DirAccess.dir_exists_absolute(dir):
		return
	var files := Array(DirAccess.get_files_at(dir))
	files.sort()
	for f: String in files:
		var name := f.trim_suffix(".import").trim_suffix(".remap")
		if name.ends_with(".png") and not _files.has(name):
			_files[name] = dir.path_join(name)
	var dirs := Array(DirAccess.get_directories_at(dir))
	dirs.sort()
	for d: String in dirs:
		if not d.begins_with(".") and not d.begins_with("_"):
			_scan_dir(dir.path_join(d), depth + 1)


## Loads an imported PNG, or reads it straight from disk if it has not been
## imported (fresh art folders, or folders behind a .gdignore).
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
