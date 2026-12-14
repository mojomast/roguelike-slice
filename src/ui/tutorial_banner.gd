class_name TutorialBanner
extends Control
## Bottom training card. The root ignores the mouse so the ship still flies;
## only SKIP takes a click. Letter and tab keys are consumed while `listen`
## asks for them, so a typing "P" does not also pause.

signal skip_pressed
signal letter_typed(ch: String)
signal tab_pressed(direction: int)

const DISPLAY_FONT := preload("res://assets/fonts/Bungee-Regular.ttf")
const BODY_FONT := preload("res://assets/fonts/ChakraPetch-SemiBold.ttf")
const CYAN := Color(0.45, 1.0, 1.05)
const GOLD := Color(1.0, 0.82, 0.24)
const INK := Color(0.9, 0.94, 0.98)
const CARD_H := 168.0
## Leaves the power bar (hud layout y=662) clear at 1280x720.
const BAR_CLEAR := 78.0

var listen := ""
var title_label: Label
var body_label: Label
var step_label: Label
var word_label: Label
var skip_button: Button
var _panel: Panel


static func card_rect(view: Vector2) -> Rect2:
	var width := minf(920.0, maxf(280.0, view.x - 64.0))
	var clear := BAR_CLEAR if view.y >= 700.0 else 16.0
	var bottom := view.y - clear
	var height := CARD_H if view.y >= 640.0 else maxf(120.0, view.y * 0.26)
	var y := bottom - height
	if y < 8.0:
		y = 8.0
		height = maxf(80.0, bottom - y)
	return Rect2((view.x - width) * 0.5, y, width, height)


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel = Panel.new()
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.04, 0.03, 0.09, 0.94)
	style.border_color = Color(0.45, 1.0, 1.05, 0.85)
	style.set_border_width_all(2)
	style.set_corner_radius_all(12)
	style.content_margin_left = 18
	style.content_margin_right = 18
	style.content_margin_top = 12
	style.content_margin_bottom = 12
	_panel.add_theme_stylebox_override("panel", style)
	add_child(_panel)
	step_label = _label(BODY_FONT, 14, GOLD)
	title_label = _label(DISPLAY_FONT, 26, CYAN)
	body_label = _label(BODY_FONT, 16, INK)
	body_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	word_label = _label(DISPLAY_FONT, 36, GOLD)
	word_label.visible = false
	skip_button = Button.new()
	skip_button.name = "SkipButton"
	skip_button.text = "SKIP"
	skip_button.focus_mode = Control.FOCUS_NONE
	skip_button.pressed.connect(func() -> void: skip_pressed.emit())
	add_child(skip_button)
	resized.connect(_layout)
	_layout()


func show_step(number: int, total: int, title: String, body: String, show_word: bool) -> void:
	visible = true
	step_label.text = "TRAINING  %d / %d" % [number, total]
	title_label.text = title
	body_label.text = body
	word_label.visible = show_word
	if not show_word:
		word_label.text = ""
	_layout()


func show_message(title: String, body: String) -> void:
	listen = ""
	show_step(0, 0, title, body, false)
	step_label.text = "TRAINING"


func set_word(word: String, progress: int) -> void:
	word_label.visible = word != ""
	if progress > 0 and progress < word.length():
		word_label.text = "%s  %s" % [word.substr(0, progress), word.substr(progress)]
	else:
		word_label.text = word


func _layout() -> void:
	if _panel == null:
		return
	var card := card_rect(size if size.x > 1.0 else Vector2(1280, 720))
	_panel.position = card.position
	_panel.size = card.size
	var inner := card.grow_individual(-18, -12, -18, -12)
	step_label.position = inner.position
	step_label.size = Vector2(inner.size.x - 120.0, 22)
	title_label.position = inner.position + Vector2(0, 22)
	title_label.size = Vector2(inner.size.x - 120.0, 34)
	body_label.position = inner.position + Vector2(0, 58)
	body_label.size = Vector2(inner.size.x, 62 if not word_label.visible else 44)
	word_label.position = inner.position + Vector2(0, 104)
	word_label.size = Vector2(inner.size.x, 44)
	skip_button.position = card.position + Vector2(card.size.x - 132.0, 16.0)
	skip_button.size = Vector2(108, 36)


func _input(event: InputEvent) -> void:
	InputGlyphs.note_event(event)
	if not visible or listen == "":
		return
	var key := event as InputEventKey
	var joy := event as InputEventJoypadButton
	if key != null:
		if not key.pressed or key.echo:
			return
		if listen == "type":
			var ch := _letter(key)
			if ch != "":
				letter_typed.emit(ch)
				get_viewport().set_input_as_handled()
		elif listen == "tabs":
			if key.keycode == KEY_Q or key.physical_keycode == KEY_Q:
				tab_pressed.emit(-1)
				get_viewport().set_input_as_handled()
			elif key.keycode == KEY_E or key.physical_keycode == KEY_E:
				tab_pressed.emit(1)
				get_viewport().set_input_as_handled()
	elif joy != null and joy.pressed and listen == "tabs":
		if joy.button_index == JOY_BUTTON_LEFT_SHOULDER:
			tab_pressed.emit(-1)
			get_viewport().set_input_as_handled()
		elif joy.button_index == JOY_BUTTON_RIGHT_SHOULDER:
			tab_pressed.emit(1)
			get_viewport().set_input_as_handled()


func _letter(key: InputEventKey) -> String:
	var code := key.unicode
	if (code >= 65 and code <= 90) or (code >= 97 and code <= 122):
		return char(code)
	if key.keycode >= KEY_A and key.keycode <= KEY_Z:
		return char(key.keycode)
	return ""


func _label(font: Font, size_px: int, color: Color) -> Label:
	var label := Label.new()
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_override("font", font)
	label.add_theme_font_size_override("font_size", size_px)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color(0.02, 0.0, 0.05))
	label.add_theme_constant_override("outline_size", 6)
	add_child(label)
	return label
