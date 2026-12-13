extends GutTest
## CreditsModel: parsing the credits text into sections, scrolling the visible
## window at a fixed line rate, the fast toggle, and skip-to-end.

const CREDITS_TEXT := """# Crew
Ada
Bob

# Music
Cy

# Thanks
Everyone
"""


func _model(text: String = CREDITS_TEXT) -> CreditsModel:
	var model := CreditsModel.new()
	model.parse(text)
	return model


func test_sections_parse_from_text() -> void:
	var model := _model()
	var sections := model.sections()
	assert_eq(sections.size(), 3)
	assert_eq(sections[0]["title"], "Crew")
	assert_eq(sections[0]["names"], ["Ada", "Bob"] as Array[String])
	assert_eq(sections[1]["title"], "Music")
	assert_eq(sections[1]["names"], ["Cy"] as Array[String])
	assert_eq(sections[2]["title"], "Thanks")
	assert_eq(sections[2]["names"], ["Everyone"] as Array[String])
	assert_eq(model.total_lines(), 7, "three headings plus four names, blanks ignored")


func test_scroll_position_and_visible_lines() -> void:
	var model := _model()
	var first := model.visible_lines(3)
	assert_eq(first.size(), 3)
	assert_eq(first[0]["text"], "Crew")
	assert_true(first[0]["is_heading"])
	assert_eq(first[1]["text"], "Ada")
	assert_false(first[1]["is_heading"])

	model.tick(0.5)
	assert_eq(model.visible_lines(3)[0]["text"], "Ada")
	var second := model.visible_lines(3)
	assert_eq(second.size(), 3)
	assert_eq(second[0]["text"], "Ada")
	assert_false(second[0]["is_heading"])
	assert_eq(second[1]["text"], "Bob")
	assert_eq(second[2]["text"], "Music")
	assert_true(second[2]["is_heading"])


func test_skip_and_finish() -> void:
	var model := _model()
	assert_false(model.is_finished())
	model.skip()
	assert_true(model.is_finished())
	var tail := model.visible_lines(5)
	assert_eq(tail.size(), 1, "the last line is at the top after skip")
	assert_eq(tail[0]["text"], "Everyone")
	model.tick(100.0)
	assert_true(model.is_finished())
	assert_eq(model.visible_lines(5)[0]["text"], "Everyone")


func test_fast_scroll_speeds_up() -> void:
	var normal := _model()
	normal.tick(1.0)
	var normal_line: String = normal.visible_lines(1)[0]["text"]

	var fast := _model()
	fast.set_fast(true)
	fast.tick(1.0)
	var fast_line: String = fast.visible_lines(1)[0]["text"]

	assert_eq(normal_line, "Bob", "normal speed covers two lines per second")
	assert_ne(fast_line, normal_line, "fast speed covers more lines")
	assert_almost_eq(float(CreditsModel.SCROLL_LINES_PER_S), 2.0, 0.0001)
	var probe := _model()
	probe.set_fast(true)
	probe.tick(0.5)
	assert_eq(probe.visible_lines(1)[0]["text"], "Cy", "fast is four times normal")
