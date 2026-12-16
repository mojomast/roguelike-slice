extends GutTest
## The main scene wires every system, and a run starts from the EventBus.


func test_main_scene_composition_and_start() -> void:
	var main: Node = add_child_autofree(preload("res://src/core/main.tscn").instantiate())
	for path in ["Glow", "World", "NeonStorm", "Camera", "PostStack", "UI/Hud", "UI/DraftPicker", "UI/TitleScreen",
			"UI/EndScreen", "Audio", "SkinManager", "VfxEventBinder", "RunController"]:
		assert_not_null(main.get_node_or_null(path), path)
	assert_gt((main.get_node("UI") as CanvasLayer).layer, GlowSetup.CANVAS_MAX_LAYER, "HUD above the glow")
	var run: RunController = main.get_node("RunController")
	EventBus.start_requested.emit(99)
	assert_true(run.weapon_access.panel.request_keep(), "opening choice precedes combat")
	assert_eq(run.state, RunController.State.PLAYING)
	assert_true(run.world.running)
	main.get_tree().paused = false
