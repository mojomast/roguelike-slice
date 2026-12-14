extends GutTest
## WIRE-GRADE: the results screen prints the sector grade for a real run and
## leaves it off bot / read-only runs, exactly like the achievement line.

const END_SCREEN := preload("res://src/ui/end_screen.tscn")


class FakeRunController extends RunController:
	func _ready() -> void:
		pass


func test_end_screen_shows_a_grade_line() -> void:
	var screen: EndScreen = add_child_autofree(END_SCREEN.instantiate())
	var stats := _stats()
	screen._on_run_ended(false, stats)
	var letter := EndScreen.grade_letter(stats)
	assert_string_contains(screen.stats_label.text, "GRADE: " + letter,
		"the results screen prints the sector grade")
	var lines := screen.stats_label.text.split("\n")
	assert_eq(lines[lines.size() - 1], "GRADE: " + letter,
		"the grade is the last stats line")
	assert_true(screen.scroll.is_ancestor_of(screen.stats_label),
		"the grade line stays inside the stats scroll area")


func test_grade_line_hidden_for_autoplay() -> void:
	var main := Node.new()
	main.name = "Main"
	add_child_autofree(main)
	var rc := FakeRunController.new()
	rc.name = "RunController"
	rc.autoplay = true
	main.add_child(rc)
	var ui := Node.new()
	ui.name = "UI"
	main.add_child(ui)
	var screen: EndScreen = END_SCREEN.instantiate()
	ui.add_child(screen)
	screen._on_run_ended(false, _stats())
	assert_false(screen.stats_label.text.contains("GRADE:"),
		"bot runs never get a grade line")


func _stats() -> Dictionary:
	return {
		"seed": 7,
		"score": 91278,
		"kills": 140,
		"max_chain": 26,
		"grazes": 4,
		"capsules": 27,
		"deaths": 1,
		"sectors_cleared": 1,
		"sector": 1,
		"total_sectors": 5,
		"upgrades": [],
		"relics": "",
		"endless_waves": 0,
	}
