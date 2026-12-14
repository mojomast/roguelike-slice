extends GutTest
## Walks scenes and resources for missing textures, audio, shaders and
## animations, then lists asset-folder files nothing references. Skin and
## track folders count as references: art is found by directory scan, not by
## a hard-coded path. Review contact sheets are listed and are not failures.

const Policy := preload("res://tools/release/web_shrink/policy.gd")
const ASSET_EXT := ["png", "jpg", "jpeg", "webp", "ogg", "wav", "mp3", "ttf", "otf", "gdshader", "gdshaderinc"]
const TEXT_EXT := ["gd", "tscn", "tres", "gdshader", "gdshaderinc", "cfg"]


func test_referenced_assets_load_and_orphans_are_listed() -> void:
	var referenced := {}
	var folders := _scanned_folders()
	_collect_path_refs(referenced)
	for folder in folders:
		_mark_tree(String(folder), referenced)
	# Loaded by constructed paths, not by a literal res:// file string.
	_mark_tree("res://assets/audio", referenced)
	_mark_tree("res://assets/ui/stage_select", referenced)
	_mark_tree("res://assets/ui/typing/abilities", referenced)
	var broken: Array[String] = []
	var checked := 0
	for key in referenced.keys():
		var path := String(key)
		if not _is_asset(path):
			continue
		checked += 1
		if not _present(path) or not _loads(path):
			broken.append(path)
	broken.sort()
	var orphans := _orphans(referenced, folders)
	print("ASSET AUDIT")
	print("referenced_assets=%d checked_loads=%d broken=%d orphans=%d scanned_folders=%d" % [
		_asset_count(referenced), checked, broken.size(), orphans.size(), folders.size()])
	if broken.is_empty():
		print("broken: none")
	else:
		print("broken:")
		for path in broken:
			print("  %s" % path)
	if orphans.is_empty():
		print("orphans: none")
	else:
		print("orphans:")
		for path in orphans:
			print("  %s" % path)
	assert_eq(broken.size(), 0, "every referenced asset exists and loads:\n%s" % "\n".join(broken))


func _scanned_folders() -> PackedStringArray:
	var out := PackedStringArray()
	for res in ResourceDirectory.load_all("res://data/art"):
		if res is SkinDef:
			var skin := res as SkinDef
			for dir in skin.folders():
				if dir != "" and not out.has(dir):
					out.append(dir)
	for res in ResourceDirectory.load_all("res://data/levels"):
		if res is LevelDef:
			var level := res as LevelDef
			if level.track != null and level.track.art_root != "":
				var root := level.track.art_root
				if not out.has(root):
					out.append(root)
	return out


func _collect_path_refs(referenced: Dictionary) -> void:
	var pending: Array[String] = ["res://"]
	while not pending.is_empty():
		var dir: String = pending.pop_back()
		if dir.begins_with("res://.godot") or dir.begins_with("res://addons/gut"):
			continue
		if dir.begins_with("res://tests") or dir.begins_with("res://docs"):
			continue
		for file_name in DirAccess.get_files_at(dir):
			var path := dir.path_join(file_name)
			var ext := path.get_extension().to_lower()
			if not TEXT_EXT.has(ext):
				continue
			var text := FileAccess.get_file_as_string(path)
			_take_res_paths(text, referenced)
		for sub in DirAccess.get_directories_at(dir):
			if sub.begins_with("."):
				continue
			pending.append(dir.path_join(sub))


func _take_res_paths(text: String, referenced: Dictionary) -> void:
	var from := 0
	while true:
		var at := text.find("res://", from)
		if at < 0:
			return
		var end := at + 6
		while end < text.length():
			var ch := text.unicode_at(end)
			var ok := (ch >= 48 and ch <= 57) or (ch >= 65 and ch <= 90) or (ch >= 97 and ch <= 122)
			ok = ok or ch == 95 or ch == 45 or ch == 46 or ch == 47 or ch == 43
			if not ok:
				break
			end += 1
		var path := text.substr(at, end - at)
		while path.ends_with(".") or path.ends_with("/"):
			path = path.substr(0, path.length() - 1)
		if path.get_extension() != "":
			referenced[path] = true
		from = end


func _mark_tree(dir: String, referenced: Dictionary) -> void:
	if not DirAccess.dir_exists_absolute(dir):
		return
	for file_name in DirAccess.get_files_at(dir):
		if file_name.ends_with(".import") or file_name.ends_with(".uid"):
			continue
		referenced[dir.path_join(file_name)] = true
	for sub in DirAccess.get_directories_at(dir):
		if sub.begins_with("_") or sub.begins_with("."):
			continue
		_mark_tree(dir.path_join(sub), referenced)


func _orphans(referenced: Dictionary, folders: PackedStringArray) -> PackedStringArray:
	var out: Array[String] = []
	_walk_assets("res://assets", referenced, folders, out)
	out.sort()
	var packed := PackedStringArray()
	for path in out:
		packed.append(path)
	return packed


func _walk_assets(dir: String, referenced: Dictionary, folders: PackedStringArray, out: Array[String]) -> void:
	for file_name in DirAccess.get_files_at(dir):
		if file_name.ends_with(".import") or file_name.ends_with(".uid"):
			continue
		var path := dir.path_join(file_name)
		if not _is_asset(path):
			continue
		if referenced.has(path):
			continue
		if _under(path, folders):
			continue
		if Policy.is_review_art(path):
			continue
		out.append(path)
	for sub in DirAccess.get_directories_at(dir):
		if sub.begins_with("_") or sub.begins_with("."):
			continue
		_walk_assets(dir.path_join(sub), referenced, folders, out)


func _under(path: String, folders: PackedStringArray) -> bool:
	for folder in folders:
		if path.begins_with(folder.trim_suffix("/") + "/"):
			return true
	return false


func _is_asset(path: String) -> bool:
	return ASSET_EXT.has(path.get_extension().to_lower())


func _asset_count(referenced: Dictionary) -> int:
	var n := 0
	for key in referenced.keys():
		if _is_asset(String(key)):
			n += 1
	return n


func _present(path: String) -> bool:
	if ResourceLoader.exists(path):
		return true
	return FileAccess.file_exists(ProjectSettings.globalize_path(path))


func _loads(path: String) -> bool:
	var ext := path.get_extension().to_lower()
	if ext == "png" or ext == "jpg" or ext == "jpeg" or ext == "webp":
		if ResourceLoader.exists(path):
			var tex := load(path) as Texture2D
			return tex != null and tex.get_width() > 0 and tex.get_height() > 0
		var image := Image.new()
		if image.load(ProjectSettings.globalize_path(path)) != OK:
			return false
		return image.get_width() > 0 and image.get_height() > 0
	var res: Resource = load(path)
	if res == null:
		return false
	if ext == "gdshader" or ext == "gdshaderinc":
		return res is Shader or res is ShaderInclude
	if ext == "ogg" or ext == "wav" or ext == "mp3":
		return res is AudioStream
	if ext == "ttf" or ext == "otf":
		return res is Font
	return true
