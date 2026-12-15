extends SceneTree
## Films one still per woven build into site/media/builds.
## The shell passes --weave-live. Each shot uses the same lock as --weave=:
## a combo id, or a comma-separated layer list for an unnamed stack.
##
## One card:
##   godot --path . --rendering-method gl_compatibility -s tools/site/capture_builds.gd -- \
##     --weave-live --weave=sun_lance --level=level_1 --seed=21 \
##     --out=site/media/builds/sun_lance.webp
##
## Every card (the presenter reads one --weave= per process, so --all applies
## each plan entry through that same lock):
##   tools/site/capture_builds.sh


func _init() -> void:
	var opts := _options(OS.get_cmdline_user_args())
	if not bool(opts["live"]):
		push_error("capture_builds requires --weave-live")
		quit(1)
		return
	call_deferred("_go", opts)


func _options(args: PackedStringArray) -> Dictionary:
	var out := {"live": false, "all": false, "weave": "", "level": "level_1", "seed": 21, "out": "", "shots": ""}
	for arg in args:
		var text := str(arg)
		if text == "--weave-live":
			out["live"] = true
		elif text == "--all":
			out["all"] = true
		elif text.begins_with("--weave="):
			out["weave"] = text.trim_prefix("--weave=")
		elif text.begins_with("--level="):
			out["level"] = text.trim_prefix("--level=")
		elif text.begins_with("--seed="):
			out["seed"] = int(text.trim_prefix("--seed="))
		elif text.begins_with("--out="):
			out["out"] = text.trim_prefix("--out=")
		elif text.begins_with("--shots="):
			out["shots"] = text.trim_prefix("--shots=")
	return out


func _go(opts: Dictionary) -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	DisplayServer.window_set_size(Vector2i(1280, 720))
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
	var shots: Array = []
	if bool(opts["all"]):
		shots = _read_shots(str(opts["shots"]))
	else:
		if str(opts["weave"]) == "" or str(opts["out"]) == "":
			push_error("pass --weave= and --out=, or --all --shots=")
			quit(1)
			return
		shots.append({"id": str(opts["weave"]), "weave": str(opts["weave"]), "level": str(opts["level"]), "seed": int(opts["seed"]), "out": str(opts["out"])})
	if shots.is_empty():
		push_error("no shots")
		quit(1)
		return
	for shot in shots:
		var spec: String = str(shot["weave"])
		var parked: String = str(shot.get("parked", ""))
		var do_swap := bool(shot.get("swap", false))
		var level_id: String = str(shot["level"])
		var seed := int(shot["seed"])
		var rel: String = str(shot["out"])
		rc.set("_start_level", StringName(level_id))
		rc.set("_cli_seed", seed)
		rc.call("start_run", seed)
		var world: Node = rc.get("world")
		var level: Object = rc.get("level")
		var got := ""
		if level != null:
			got = String(level.get("id"))
		if world == null or got != level_id:
			push_error("did not start %s (level %s)" % [level_id, got])
			quit(1)
			return
		var locked := false
		var weapons: Node
		var ctx: Object = world.get("ctx")
		var start_ticks := int(world.get("tick_count"))
		var guard := 0
		var enemy_count := 0
		var elapsed := 0
		var best_image: Image
		var best_enemies := -1
		var best_elapsed := 0
		while guard < 1400:
			await physics_frame
			guard += 1
			if not locked:
				weapons = _find_weapons(main)
				if weapons != null:
					_lock_weave(weapons, spec)
					if parked != "":
						_arm_rack(rc, spec, parked, 0, 0.0)
					locked = true
			elapsed = int(world.get("tick_count")) - start_ticks
			ctx = world.get("ctx")
			enemy_count = _enemy_count(ctx)
			# Keep the busiest frame. Full scale clears a lane fast, so the
			# first dense wave is the one that still has enemies and shots.
			if locked and elapsed >= 90 and guard % 8 == 0 and enemy_count >= best_enemies:
				var snap := root.get_viewport().get_texture().get_image()
				if snap != null and not snap.is_empty():
					best_image = snap.duplicate()
					best_enemies = enemy_count
					best_elapsed = elapsed
			if locked and elapsed >= 520 and best_enemies >= 3:
				break
			if elapsed >= 800:
				break
		if not locked:
			push_error("weave did not lock for %s" % spec)
			quit(1)
			return
		var image := best_image
		enemy_count = best_enemies
		elapsed = best_elapsed
		if do_swap and parked != "" and weapons != null:
			# The parked gun comes up. Gold flash marks that row while its weave fires.
			_lock_weave(weapons, parked)
			_arm_rack(rc, parked, spec, 1, 1.0)
			var run: Object = rc.get("run")
			if run != null and run.get("rack") != null:
				run.get("rack").set("anim", 0.28)
			for _i in 8:
				await physics_frame
			_arm_rack(rc, parked, spec, 1, 1.0)
			await process_frame
			image = root.get_viewport().get_texture().get_image()
			if image != null:
				image = image.duplicate()
			elapsed = int(world.get("tick_count")) - start_ticks
		if image == null or image.is_empty():
			push_error("empty capture for %s" % spec)
			quit(1)
			return
		if image.get_width() != 1280 or image.get_height() != 720:
			push_error("capture %s is %dx%d, want 1280x720" % [spec, image.get_width(), image.get_height()])
			quit(1)
			return
		if image.get_format() != Image.FORMAT_RGBA8:
			image.convert(Image.FORMAT_RGBA8)
		var path := ProjectSettings.globalize_path("res://" + rel.trim_prefix("res://"))
		DirAccess.make_dir_recursive_absolute(path.get_base_dir())
		var quality := 0.74
		var err := image.save_webp(path, true, quality)
		var bytes := FileAccess.get_file_as_bytes(path).size()
		while bytes > 280000 and quality > 0.34:
			quality -= 0.06
			err = image.save_webp(path, true, quality)
			bytes = FileAccess.get_file_as_bytes(path).size()
		print("captured %s ticks=%d enemies=%d bytes=%d q=%.2f -> %s (%d)" % [
			shot["id"], elapsed, enemy_count, bytes, quality, path, err])
		if err != OK or bytes < 8000 or enemy_count < 2:
			push_error("capture %s failed err=%d bytes=%d enemies=%d" % [shot["id"], err, bytes, enemy_count])
			quit(1)
			return
	quit(0)


func _read_shots(rel: String) -> Array:
	var path := rel
	if not path.is_absolute_path():
		path = ProjectSettings.globalize_path("res://" + rel.trim_prefix("res://"))
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		push_error("cannot read %s" % path)
		return []
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if parsed is Array:
		return parsed
	push_error("shot plan is not a list")
	return []


func _ids_for(spec: String) -> PackedStringArray:
	var demo := PackedStringArray()
	var lib: Script = load("res://src/weapons/layers/layer_library.gd")
	var named: Object = lib.call("combo", StringName(spec))
	if named != null:
		var requires: Variant = named.get("requires")
		if requires is PackedStringArray:
			return requires
		if requires is Array:
			for entry in requires:
				demo.append(str(entry))
			return demo
	for piece in spec.split(","):
		var id := piece.strip_edges()
		if id != "":
			demo.append(id)
	return demo


func _summary_for(spec: String) -> String:
	var stack: Object = load("res://src/weapons/layers/layer_stack.gd").new()
	for id in _ids_for(spec):
		stack.call("add_layer", StringName(id))
	return str(stack.call("compact"))


func _arm_rack(rc: Node, live_spec: String, parked_spec: String, active: int, flash: float) -> void:
	var run: Object = rc.get("run")
	if run == null:
		return
	var rack: Object = run.get("rack")
	if rack == null:
		return
	var slots: Variant = rack.get("slots")
	if not (slots is Array) or (slots as Array).size() < 2:
		return
	var rows: Array = slots
	rows[active].set("summary", _summary_for(live_spec))
	rows[1 - active].set("summary", _summary_for(parked_spec))
	rack.set("active", active)
	if flash > 0.0:
		rack.set("anim", 0.28)
	rack.call("announce", flash)


func _lock_weave(system: Node, spec: String) -> void:
	var view: Object = system.get("weave_view")
	if view == null:
		return
	var demo := _ids_for(spec)
	view.set("_locked", true)
	view.set("_demo", demo)
	view.set("_cli_read", true)
	view.set("_revision", -1)
	view.set("_mod_sig", "")
	view.set("_signature", "")


func _find_weapons(node: Node) -> Node:
	if node.get("weave_view") != null and node.get("weave") != null:
		return node
	for child in node.get_children():
		var found := _find_weapons(child)
		if found != null:
			return found
	return null


func _enemy_count(ctx: Object) -> int:
	if ctx == null:
		return 0
	var enemies: Variant = ctx.get("enemies")
	if enemies is Array:
		return enemies.size()
	return 0
