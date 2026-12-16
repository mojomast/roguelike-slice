class_name HowToPlay
extends Control
## Controls page. Copy comes from TutorialCatalog, which reads InputSetup and
## the power-bar data, so the page stays aligned with the real bindings.
## Esc, Enter or CLOSE dismisses it. Process mode is ALWAYS so pause can host it.

signal closed

const DISPLAY_FONT := preload("res://assets/fonts/Bungee-Regular.ttf")
const BODY_FONT := preload("res://assets/fonts/ChakraPetch-SemiBold.ttf")
const CYAN := Color(0.45, 1.0, 1.05)
const GOLD := Color(1.0, 0.82, 0.24)
const INK := Color(0.9, 0.94, 0.98)

var close_button: Button
var _sections: VBoxContainer
var _layout: PowerBarDef


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.01, 0.05, 0.82)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 36)
	margin.add_theme_constant_override("margin_right", 36)
	margin.add_theme_constant_override("margin_top", 28)
	margin.add_theme_constant_override("margin_bottom", 24)
	add_child(margin)
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.05, 0.04, 0.1, 0.96)
	style.border_color = Color(0.45, 1.0, 1.05, 0.75)
	style.set_border_width_all(2)
	style.set_corner_radius_all(14)
	style.content_margin_left = 22
	style.content_margin_right = 22
	style.content_margin_top = 16
	style.content_margin_bottom = 16
	panel.add_theme_stylebox_override("panel", style)
	margin.add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.size_flags_vertical = Control.SIZE_EXPAND_FILL
	panel.add_child(column)
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 12)
	column.add_child(header)
	var title := Label.new()
	title.text = "HOW TO PLAY"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_override("font", DISPLAY_FONT)
	title.add_theme_font_size_override("font_size", 32)
	title.add_theme_color_override("font_color", CYAN)
	title.add_theme_color_override("font_outline_color", Color(0.02, 0.0, 0.05))
	title.add_theme_constant_override("outline_size", 8)
	header.add_child(title)
	close_button = Button.new()
	close_button.name = "CloseButton"
	close_button.text = "CLOSE"
	close_button.pressed.connect(close)
	header.add_child(close_button)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(scroll)
	_sections = VBoxContainer.new()
	_sections.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_sections.add_theme_constant_override("separation", 12)
	scroll.add_child(_sections)


## Draws above the HUD, the title column and the training card.
func mount_on(host: Node) -> void:
	var layer := CanvasLayer.new()
	layer.name = "HowToPlayLayer"
	layer.layer = 90
	host.add_child(layer)
	layer.add_child(self)


func open(layout: PowerBarDef = null) -> void:
	_layout = layout
	_rebuild()
	visible = true
	close_button.grab_focus.call_deferred()


func close() -> void:
	if not visible:
		return
	visible = false
	closed.emit()


func section_count() -> int:
	return _sections.get_child_count() if _sections != null else 0


func _rebuild() -> void:
	if _sections == null:
		return
	for child in _sections.get_children():
		child.queue_free()
	var sections := TutorialCatalog.how_to_sections(_layout)
	sections.insert(1, {
		"title": "Focus & Overdrive",
		"body": "Hold Left Alt or tilt the right stick down for precision flight at 40% speed (max 120 px/s). The bright dot shows your hitbox. The ring drains as invulnerability runs out. Press H or flick the right stick up to activate Overdrive when ready.",
	})
	for row: Dictionary in sections:
		var block := VBoxContainer.new()
		block.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		block.add_theme_constant_override("separation", 2)
		var heading := Label.new()
		heading.text = String(row.get("title", ""))
		heading.add_theme_font_override("font", DISPLAY_FONT)
		heading.add_theme_font_size_override("font_size", 18)
		heading.add_theme_color_override("font_color", GOLD)
		block.add_child(heading)
		var body := Label.new()
		body.text = String(row.get("body", ""))
		body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		body.add_theme_font_override("font", BODY_FONT)
		body.add_theme_font_size_override("font_size", 16)
		body.add_theme_color_override("font_color", INK)
		block.add_child(body)
		var lesson := String(row.get("lesson", ""))
		if lesson != "":
			var practice := Button.new()
			practice.name = "Practice_%s" % lesson
			var done := false
			var rc := _controller()
			if rc != null and rc.profile != null:
				done = rc.profile.has_lesson(lesson)
			practice.text = "PASSED  ·  PRACTICE" if done else "PRACTICE"
			practice.pressed.connect(_practice.bind(lesson))
			block.add_child(practice)
		_sections.add_child(block)


func _controller() -> RunController:
	var node: Node = self
	while node != null:
		var found := node.get_node_or_null("RunController") as RunController
		if found != null:
			return found
		node = node.get_parent()
	return null


func _practice(lesson: String) -> void:
	var rc := _controller()
	close()
	if rc == null:
		return
	rc.tutorial_lessons = PackedStringArray([lesson])
	rc.tutorial_pending = true
	if get_tree() != null and get_tree().paused:
		get_tree().paused = false
		EventBus.pause_toggled.emit(false)
	EventBus.start_requested.emit(-1)


func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("ui_cancel") or event.is_action_pressed("pause") or event.is_action_pressed("confirm"):
		close()
		get_viewport().set_input_as_handled()
