extends GutTest


func test_registers_shooter_actions() -> void:
	InputSetup.ensure_actions()
	for action in ["move_up", "move_down", "move_left", "move_right", "fire", "power", "skin_next",
			"skin_prev", "toggle_crt", "toggle_film_mode", "pick_1"]:
		assert_true(InputMap.has_action(action), action)
