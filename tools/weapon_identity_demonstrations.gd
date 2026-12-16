extends SceneTree
## godot --path . --fixed-fps 60 -s tools/weapon_identity_demonstrations.gd
##   -- --skip-intro --film [--demo=ghost] [--metrics=user://demos.json]


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var script := load("res://tests/helpers/identity_demo.gd") as GDScript
	var recipes: Array = script.RECIPES.keys()
	var path := "user://identity_demonstrations.json"
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--demo="):
			var name := arg.trim_prefix("--demo=")
			if not recipes.has(name):
				push_error("Unknown demonstration: " + name)
				quit(2)
				return
			recipes = [name]
		if arg.begins_with("--metrics="):
			path = arg.trim_prefix("--metrics=")
	var reports: Array[Dictionary] = []
	for recipe: String in recipes:
		var demo: Variant = script.new()
		var errors: Array[String] = demo.start(root, recipe)
		if not errors.is_empty():
			push_error(errors)
			quit(1)
			return
		await process_frame
		while not demo.done():
			demo.advance()
			await process_frame
		reports.append(demo.report)
		print("DEMO ", recipe, " ", demo.report.effects.keys(), " damage entries: ", demo.report.damage.size())
		demo.close()
		await process_frame
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		push_error("Cannot write metrics: " + path)
		quit(1)
		return
	file.store_string(JSON.stringify(reports, "\t"))
	file.close()
	print("Identity demo measurements: ", ProjectSettings.globalize_path(path))
	quit()
