extends SceneTree

const MAIN_SCENE_PATH := "res://src/core/main.tscn"
const FRAME_COUNT := 120
const CLEANUP_FRAMES := 2
const RUN_SEED := 7


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var packed := load(MAIN_SCENE_PATH) as PackedScene
	if packed == null:
		printerr("LEAK_PROBE: could not load ", MAIN_SCENE_PATH)
		quit(1)
		return
	var main: Node = packed.instantiate()
	root.add_child(main)
	var event_bus := root.get_node_or_null("EventBus")
	if event_bus != null:
		event_bus.emit_signal("start_requested", RUN_SEED)
	for _frame in FRAME_COUNT:
		await process_frame
	main.free()
	for _frame in CLEANUP_FRAMES:
		await process_frame
	print("LEAK_PROBE: main scene freed after ", FRAME_COUNT, " frames")
	quit()
