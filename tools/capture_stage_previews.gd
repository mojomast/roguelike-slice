extends SceneTree
## HUD-free stage cards. xvfb, not --headless. Game scripts are loaded at run
## time: a -s MainLoop is compiled before the project autoloads exist.
##   xvfb-run -a -s "-screen 0 1920x1080x24" godot --path . \
##     --rendering-method gl_compatibility -s tools/capture_stage_previews.gd -- \
##     --film --skip-intro

func _init() -> void:
	var only := ""
	for arg in OS.get_cmdline_user_args():
		if str(arg).begins_with("--level="):
			only = str(arg).trim_prefix("--level=")
	var levels: PackedStringArray = PackedStringArray(["level_1", "level_2", "level_3", "level_4", "level_5"])
	if only != "":
		levels = PackedStringArray([only])
	call_deferred("_go", levels)


func _go(levels: PackedStringArray) -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	DisplayServer.window_set_size(Vector2i(1600, 900))
	var packed := load("res://src/core/main.tscn") as PackedScene
	if packed == null:
		push_error("main scene failed to load")
		quit(1)
		return
	var main := packed.instantiate()
	root.add_child(main)
	var rc: Node = main.get_node("RunController")
	rc.set("autoplay", true)
	rc.set("film_mode", true)
	var profile: Object = rc.get("profile")
	if profile != null:
		profile.set("read_only", true)
	var bus := root.get_node_or_null("EventBus")
	if bus != null:
		bus.emit_signal("film_mode_changed", true)
	var dir := ProjectSettings.globalize_path("res://assets/ui/stage_select")
	DirAccess.make_dir_recursive_absolute(dir)
	for level_id in levels:
		rc.set("_start_level", StringName(level_id))
		rc.set("_cli_seed", 7)
		rc.call("start_run", 7)
		_hide_ui(main)
		var world: Node = rc.get("world")
		var level: Object = rc.get("level")
		var got := ""
		if level != null:
			got = String(level.get("id"))
		if world == null or got != level_id:
			push_error("did not start %s (level %s)" % [level_id, got])
			quit(1)
			return
		var ctx: Object = world.get("ctx")
		var start_ticks := int(world.get("tick_count"))
		var guard := 0
		var enemy_count := 0
		var elapsed := 0
		while guard < 1600:
			await physics_frame
			guard += 1
			elapsed = int(world.get("tick_count")) - start_ticks
			enemy_count = _enemy_count(ctx)
			if enemy_count >= 2 and elapsed >= 150:
				break
			if elapsed >= 900:
				break
		for _i in 3:
			await process_frame
		_hide_ui(main)
		var image := root.get_viewport().get_texture().get_image()
		if image == null or image.is_empty():
			push_error("empty capture for %s" % level_id)
			quit(1)
			return
		image.resize(480, 270, Image.INTERPOLATE_LANCZOS)
		var path := dir.path_join("%s.webp" % level_id)
		var quality := 0.62
		var err := image.save_webp(path, true, quality)
		var bytes := FileAccess.get_file_as_bytes(path).size()
		while bytes >= 60000 and quality > 0.32:
			quality -= 0.06
			err = image.save_webp(path, true, quality)
			bytes = FileAccess.get_file_as_bytes(path).size()
		print("captured %s ticks=%d enemies=%d bytes=%d q=%.2f -> %s (%d)" % [
			level_id, elapsed, enemy_count, bytes, quality, path, err])
		if err != OK or bytes >= 80000 or bytes < 1000:
			push_error("preview %s failed err=%d bytes=%d" % [level_id, err, bytes])
			quit(1)
			return
	quit(0)


func _hide_ui(main: Node) -> void:
	var ui := main.get_node_or_null("UI")
	if ui != null:
		ui.set("visible", false)


func _enemy_count(ctx: Object) -> int:
	if ctx == null:
		return 0
	var enemies: Variant = ctx.get("enemies")
	if enemies is Array:
		return enemies.size()
	return 0
