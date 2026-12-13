extends SceneTree
## Read-only headless content report:
##   godot --headless --path . -s tools/content_report.gd
## Loads every .tres in the content folders, prints a markdown count table and
## the enemy ids each level's stage spawns. Writes no files.

const LEVELS_DIR := "res://data/levels"


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var rows: Array[Dictionary] = []
	var loaded := 0
	for folder: String in ContentReportLib.data_folders():
		var paths := ContentReportLib.resource_paths(folder)
		for path: String in paths:
			if load(path) == null:
				printerr("could not load: %s" % path)
				quit(1)
				return
			loaded += 1
		rows.append({"folder": folder, "count": paths.size()})
	print("Content report: %d resources loaded" % loaded)
	print("")
	print(ContentReportLib.format_table(rows))
	print("")
	print("## Enemies per level")
	for path: String in ContentReportLib.resource_paths(LEVELS_DIR):
		var level := load(path) as LevelDef
		if level == null:
			printerr("could not load level: %s" % path)
			quit(1)
			return
		print("- %s: %s" % [String(level.id), ", ".join(enemy_ids(level))])
	quit()


## Unique enemy ids spawned by the level's stage waves, sorted.
static func enemy_ids(level: LevelDef) -> PackedStringArray:
	var ids := PackedStringArray()
	if level.stage == null:
		return ids
	for wave: WaveDef in level.stage.waves:
		if wave.enemy == null:
			continue
		var id := String(wave.enemy.id)
		if not id.is_empty() and not ids.has(id):
			ids.append(id)
	ids.sort()
	return ids
