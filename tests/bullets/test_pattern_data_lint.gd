extends GutTest
## TST-14 contract tests: every shipped PatternDef validates. Patterns are
## pure data, so a bad count, speed or burst gap fails before it reaches a run.
## Enemy and boss patterns are referenced by enemies, bosses and typing
## segments; player weapon patterns by data/weapons. Every pattern must be
## reachable from one of those content folders.

const PATTERN_DIR := "res://data/patterns"
const USED_BY_DIRS: Array[String] = [
	"res://data/enemies",
	"res://data/bosses",
	"res://data/typing",
	"res://data/weapons",
]


func _pattern_paths() -> Array[String]:
	var paths: Array[String] = []
	var dir := DirAccess.open(PATTERN_DIR)
	assert_not_null(dir, "data/patterns/ is readable")
	if dir == null:
		return paths
	for file_name in dir.get_files():
		if file_name.ends_with(".tres"):
			paths.append("%s/%s" % [PATTERN_DIR, file_name])
	paths.sort()
	return paths


func _collect_tres_files(root: String, out: Array[String]) -> void:
	var dir := DirAccess.open(root)
	if dir == null:
		return
	for file_name in dir.get_files():
		if file_name.ends_with(".tres"):
			out.append("%s/%s" % [root, file_name])
	for sub_dir in dir.get_directories():
		_collect_tres_files("%s/%s" % [root, sub_dir], out)


func _referenced_pattern_paths() -> Dictionary:
	var referenced := {}
	var pattern_paths := _pattern_paths()
	var files: Array[String] = []
	for root in USED_BY_DIRS:
		_collect_tres_files(root, files)
	for path in files:
		var file := FileAccess.open(path, FileAccess.READ)
		if file == null:
			continue
		var text := file.get_as_text()
		file.close()
		for pattern_path in pattern_paths:
			if text.contains(pattern_path):
				referenced[pattern_path] = true
	return referenced


func test_every_pattern_has_positive_counts_and_speeds() -> void:
	var paths := _pattern_paths()
	assert_gt(paths.size(), 0, "data/patterns/ ships at least one pattern")
	for path in paths:
		var pattern := load(path) as PatternDef
		assert_not_null(pattern, "%s loads as a PatternDef" % path)
		if pattern == null:
			continue
		assert_gte(pattern.count, 1, "%s fires at least one bullet" % path)
		assert_gt(pattern.speed, 0.0, "%s moves its bullets forward" % path)
		assert_gte(pattern.bursts, 1, "%s fires at least one burst" % path)
		if pattern.bursts > 1:
			assert_gt(
				pattern.burst_gap,
				0.0,
				"%s spaces its looping bursts apart" % path
			)


func test_pattern_bullet_defs_load() -> void:
	var paths := _pattern_paths()
	assert_gt(paths.size(), 0, "data/patterns/ ships at least one pattern")
	for path in paths:
		var pattern := load(path) as PatternDef
		assert_not_null(pattern, "%s loads as a PatternDef" % path)
		if pattern == null:
			continue
		assert_not_null(pattern.bullet, "%s has a BulletDef" % path)
		if pattern.bullet == null:
			continue
		assert_ne(pattern.bullet.id, &"", "%s bullet has an id" % path)


func test_pattern_ids_are_unique_and_every_pattern_is_used() -> void:
	var paths := _pattern_paths()
	var ids := {}
	for path in paths:
		var pattern := load(path) as PatternDef
		assert_not_null(pattern, "%s loads as a PatternDef" % path)
		if pattern == null:
			continue
		assert_ne(pattern.id, &"", "%s has an id" % path)
		assert_false(ids.has(pattern.id), "%s id %s is unique" % [path, pattern.id])
		ids[pattern.id] = path
	var referenced := _referenced_pattern_paths()
	for path in paths:
		assert_true(
			referenced.has(path),
			"%s is referenced by content that fires it" % path
		)
