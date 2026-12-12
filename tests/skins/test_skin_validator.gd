extends GutTest
## SKN-1: the skin validator reports contract problems without touching the
## scanned folder. Fixtures live in user:// so no art folder is ever written.

const DIR := "user://test_skin_validator"


func before_each() -> void:
	_clear()


func after_each() -> void:
	_clear()
	SkinLibrary.rescan()


func test_missing_keys_reported() -> void:
	var dir := _dir()
	_save(dir.path_join("player_ship.png"), 128, 64, Color(0.2, 0.8, 1.0, 1.0))
	var report := SkinLibrary.report(_skin(dir))
	assert_gt(int(report["errors"]), 0, "a partial style reports errors")
	assert_gt((report["missing"] as Array).size(), 0, "missing keys are listed")
	assert_true(_has(report["missing"], "enemy_dart"), "enemy_dart is missing")
	assert_true(_has(report["missing"], "option"), "option is missing")
	assert_false(_has(report["missing"], "player_ship"), "present keys are not missing")


func test_strip_frame_width_checked() -> void:
	var dir := _dir()
	_save(dir.path_join("enemy_spinner_strip8.png"), 961, 120, Color(1.0, 0.4, 0.4, 1.0))
	var report := SkinLibrary.report(_skin(dir))
	var strip: Array = report["strip"]
	assert_gt(strip.size(), 0, "an uneven strip width is reported")
	var item: Dictionary = strip[0]
	assert_eq(String(item.get("key", "")), "enemy_spinner")
	assert_string_contains(String(item.get("problem", "")), "frame width")


func test_non_tiling_background_flagged() -> void:
	var dir := _dir()
	_save(dir.path_join("bg_layer_far.png"), 64, 36, Color(0.3, 0.2, 0.6, 1.0))
	var report := SkinLibrary.report(_skin(dir, true))
	var tiling: Array = report["tiling"]
	assert_gt(tiling.size(), 0, "a background whose edges differ is reported")
	var found := false
	for entry in tiling:
		var item: Dictionary = entry
		if String(item.get("path", "")).ends_with("bg_layer_far.png"):
			found = true
			assert_string_contains(String(item.get("problem", "")), "columns")
	assert_true(found, "the resolved background file is the flagged one")


func test_validator_is_read_only() -> void:
	var dir := _dir()
	_save(dir.path_join("player_ship.png"), 128, 64, Color(0.2, 0.8, 1.0, 1.0))
	_save(dir.path_join("bg_layer_far.png"), 64, 36, Color(0.2, 0.2, 0.4, 1.0))
	var before := _snapshot(dir)
	var report := SkinLibrary.report(_skin(dir, true))
	assert_gt(int(report["checked"]), 0, "the report actually read the folder")
	var after := _snapshot(dir)
	assert_eq(after.size(), before.size(), "no files were added or removed")
	for file in before.keys():
		assert_eq(after.get(file, -1), before[file], "%s kept its mtime" % String(file))


func _dir() -> String:
	DirAccess.make_dir_recursive_absolute(DIR)
	return DIR


func _skin(dir: String, with_map: bool = false) -> SkinDef:
	var skin := SkinDef.new()
	skin.id = "test_validator"
	skin.root_dir = dir
	if with_map:
		var map: Resource = load("res://data/art/audition_keys.tres")
		if map is ArtKeyMap:
			skin.key_map = map as ArtKeyMap
	return skin


## Writes a fixture: transparent background with a coloured block so the
## image has real alpha and, for backgrounds, two different edge columns.
func _save(path: String, width: int, height: int, color: Color) -> void:
	var img := Image.create(width, height, false, Image.FORMAT_RGBA8)
	img.fill(Color(color.r, color.g, color.b, 0.0))
	for y in maxi(1, int(height * 0.5)):
		for x in maxi(1, int(width * 0.5)):
			img.set_pixel(x, y, color)
	img.save_png(path)


func _has(items: Array, key: String) -> bool:
	for entry in items:
		var item: Dictionary = entry
		if String(item.get("key", "")) == key:
			return true
	return false


func _snapshot(dir: String) -> Dictionary:
	var out := {}
	var files := Array(DirAccess.get_files_at(dir))
	files.sort()
	for file: String in files:
		out[file] = FileAccess.get_modified_time(dir.path_join(file))
	return out


func _clear() -> void:
	if not DirAccess.dir_exists_absolute(DIR):
		return
	for file in DirAccess.get_files_at(DIR):
		DirAccess.remove_absolute(DIR.path_join(file))
	DirAccess.remove_absolute(DIR)
