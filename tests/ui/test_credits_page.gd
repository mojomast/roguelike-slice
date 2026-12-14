extends GutTest
## The title screen's CREDITS button opens the CreditsModel roll through
## MetaOverlay, and Esc / ui_cancel returns to the title.

const TITLE := preload("res://src/ui/title_screen.tscn")


func after_each() -> void:
	var shells: Array[MetaShell] = []
	_collect_shells(self, shells)
	for shell in shells:
		if is_instance_valid(shell):
			shell.release_session()
			if shell.get_parent() == self:
				shell.free()
	AccessibilityOptions.live = null


func test_title_screen_has_credits_button() -> void:
	var title := _title()
	var button := title.get_node_or_null("VBox/CreditsButton") as Button
	assert_not_null(button)
	if button == null:
		return
	assert_eq(title.credits_button, button)
	assert_eq(button.text, MetaShell.loc_key("meta.credits"))
	assert_eq(button.focus_mode, Control.FOCUS_ALL, "keyboard-navigable like the other buttons")
	var row := title.get_node_or_null("VBox/Row")
	assert_not_null(row)
	if row != null:
		assert_gt(button.get_index(), row.get_index(), "credits sits after the start row")


func test_credits_page_opens_and_shows_lines() -> void:
	var title := _title()
	var shell := _shell_of(title)
	title.credits_button.pressed.emit()
	assert_true(shell.is_open())
	assert_eq(shell.overlay.title_label.text, MetaShell.loc_key("meta.credits"))
	assert_not_null(shell.overlay.credits, "the page is driven by CreditsModel")
	assert_gt(shell.overlay.credits.total_lines(), 0)
	assert_string_contains(shell.overlay.body.text, "Capsule Drive")
	assert_string_contains(shell.overlay.body.text, "Godot")
	assert_string_contains(shell.overlay.body.text, "Orbit worker bees")


func test_credits_page_closes_back_to_title() -> void:
	var title := _title()
	var shell := _shell_of(title)
	title.credits_button.pressed.emit()
	assert_true(shell.is_open())
	var cancel := InputEventAction.new()
	cancel.action = &"ui_cancel"
	cancel.pressed = true
	shell.overlay._input(cancel)
	assert_false(shell.is_open(), "Esc / ui_cancel closes the page")
	assert_true(title.visible)
	assert_eq(shell.title_screen, title)


func _title() -> TitleScreen:
	return add_child_autofree(TITLE.instantiate()) as TitleScreen


func _shell_of(title: TitleScreen) -> MetaShell:
	return title.get_parent().get_node("MetaShell") as MetaShell


func _collect_shells(node: Node, out: Array[MetaShell]) -> void:
	if node is MetaShell:
		out.append(node as MetaShell)
	for child in node.get_children():
		_collect_shells(child, out)
