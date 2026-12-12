extends SceneTree
## Validates one art style or level against docs/ASSET_CONTRACT.md.
##
##   godot --headless -s res://tools/validate_skin.gd -- --style=<folder>
##   godot --headless -s res://tools/validate_skin.gd -- --level=<id>
##
## Prints missing keys, wrong aspect, strip frame-width and alpha problems,
## non-tiling backgrounds and the folder every key resolved from. Exits 1
## when there is any error, 0 when the set is clean. Strictly read-only: it
## never imports, saves or creates a file (assets/ is never written).


func _initialize() -> void:
	var style := ""
	var level := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--style="):
			style = arg.trim_prefix("--style=")
		elif arg.begins_with("--level="):
			level = arg.trim_prefix("--level=")
	var report: Dictionary
	if style != "":
		report = SkinLibrary.report(style)
	elif level != "":
		report = SkinLibrary.report_level(level)
	else:
		printerr("usage: -- --style=<folder> | --level=<id>")
		quit(2)
		return
	_print_report(report)
	quit(1 if int(report.get("errors", 0)) > 0 else 0)


func _print_report(report: Dictionary) -> void:
	var errors := int(report.get("errors", 0))
	print("Skin report: %s" % String(report.get("style", "")))
	print("  %d keys checked, %d error(s)" % [int(report.get("checked", 0)), errors])
	var sections: Array[String] = ["missing", "aspect", "strip", "alpha", "tiling"]
	var titles := {
		"missing": "Missing keys",
		"aspect": "Wrong aspect",
		"strip": "Wrong strip frame width",
		"alpha": "Missing alpha",
		"tiling": "Non-tiling backgrounds",
	}
	for section in sections:
		var items: Array = report.get(section, [])
		if items.is_empty():
			continue
		print("  %s:" % titles[section])
		for item in items:
			var problem: Dictionary = item
			print("    %s  %s  %s" % [String(problem.get("key", "")),
				String(problem.get("path", "")), String(problem.get("problem", ""))])
	var folders: Dictionary = report.get("folders", {})
	var keys := folders.keys()
	keys.sort()
	if not keys.is_empty():
		print("  Resolved folders:")
		for key in keys:
			print("    %s <- %s" % [String(key), String(folders[key])])
