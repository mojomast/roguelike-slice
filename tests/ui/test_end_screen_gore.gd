extends GutTest
## WIRE-4: the results screen shows GoreStats lines only after a bloody run.

const EndScreen := preload("res://src/ui/end_screen.gd")


func test_no_gore_lines_when_nothing_was_spilled() -> void:
	assert_eq(EndScreen.gore_lines({"blood_litres": 0.0, "gibs": 0}), "")
	assert_eq(EndScreen.gore_lines({}), "")


func test_gore_lines_show_litres_and_gibs() -> void:
	var text: String = EndScreen.gore_lines({"blood_litres": 12.35, "gibs": 43})
	assert_string_contains(text, "Blood spilled  12.35 L")
	assert_string_contains(text, "Gibs  43")


func test_end_screen_owns_a_gore_stats_tracker() -> void:
	var screen: Node = load("res://src/ui/end_screen.tscn").instantiate()
	add_child_autofree(screen)
	var gore := screen.get_node_or_null("GoreStats")
	assert_not_null(gore, "end screen adds a GoreStats child")
	assert_true(gore is GoreStats)
