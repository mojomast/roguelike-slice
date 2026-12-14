extends SceneTree
## Stage-select proof shots at 1600x900: briefing, recon and boss for each
## region, plus a short recon-sprite frame sequence for level 1.
##   xvfb-run -a -s "-screen 0 1920x1080x24" godot --path . \
##     --rendering-method gl_compatibility -s tools/capture_stage_select.gd

const OUT := "/opt/cursor/artifacts"
const TABS: PackedStringArray = ["briefing", "recon", "boss"]


func _init() -> void:
	call_deferred("_go")


func _go() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var vp := SubViewport.new()
	vp.name = "StageShot"
	vp.size = Vector2i(1600, 900)
	vp.transparent_bg = false
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.disable_3d = true
	root.add_child(vp)
	var screen_script := load("res://src/ui/stage_select_screen.gd") as GDScript
	if screen_script == null:
		push_error("stage select script failed to load")
		quit(1)
		return
	var screen := screen_script.new() as Control
	screen.position = Vector2.ZERO
	screen.size = Vector2(1600, 900)
	vp.add_child(screen)
	for _i in 4:
		await process_frame
	screen.call("open")
	DirAccess.make_dir_recursive_absolute(OUT)
	for index in 5:
		screen.call("select_index", index)
		for tab in TABS.size():
			screen.call("set_tab", tab)
			var until := Time.get_ticks_msec() + 320
			while Time.get_ticks_msec() < until:
				await process_frame
			var image := vp.get_texture().get_image()
			if image == null or image.is_empty():
				push_error("empty stage select shot %d %s" % [index + 1, TABS[tab]])
				quit(1)
				return
			var path := "%s/stage_select_l%d_%s.png" % [OUT, index + 1, TABS[tab]]
			var err := image.save_png(path)
			print("saved %s %dx%d err=%d" % [path, image.get_width(), image.get_height(), err])
			if err != OK:
				quit(1)
				return
	screen.call("select_index", 0)
	screen.call("set_tab", 1)
	var frames := OUT.path_join("recon_frames")
	DirAccess.make_dir_recursive_absolute(frames)
	for frame in 18:
		var until := Time.get_ticks_msec() + 70
		while Time.get_ticks_msec() < until:
			await process_frame
		var image := vp.get_texture().get_image()
		if image == null or image.is_empty():
			push_error("empty recon frame %d" % frame)
			quit(1)
			return
		var err := image.save_png("%s/frame_%02d.png" % [frames, frame])
		if err != OK:
			quit(1)
			return
	print("saved recon frames -> %s" % frames)
	quit(0)
