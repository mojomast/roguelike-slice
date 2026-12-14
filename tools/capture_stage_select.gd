extends SceneTree
## Stage-select proof shots at 1600x900, one file per highlighted region.
## Game scripts load at run time so autoloads exist (see capture_stage_previews.gd).
##   xvfb-run -a -s "-screen 0 1920x1080x24" godot --path . \
##     --rendering-method gl_compatibility -s tools/capture_stage_select.gd

const OUT := "/opt/cursor/artifacts"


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
		var until := Time.get_ticks_msec() + 450
		while Time.get_ticks_msec() < until:
			await process_frame
		var image := vp.get_texture().get_image()
		if image == null or image.is_empty():
			push_error("empty stage select shot %d" % (index + 1))
			quit(1)
			return
		var path := "%s/stage_select_%02d.png" % [OUT, index + 1]
		var err := image.save_png(path)
		print("saved %s %dx%d err=%d" % [path, image.get_width(), image.get_height(), err])
		if err != OK:
			quit(1)
			return
	quit(0)
