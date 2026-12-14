class_name StageSelectScreen
extends Control
## Full-screen stage select. Regions 1-4 launch a wrapping campaign. Region 5
## is shown locked. Drawn with the title's neon frames; motion is a handful of
## lines and a 6px preview drift, safe for the gl_compatibility web export.

signal launch_requested(stage_number: int)
signal closed

const DISPLAY_FONT := preload("res://assets/fonts/Bungee-Regular.ttf")
const BODY_FONT := preload("res://assets/fonts/ChakraPetch-SemiBold.ttf")
const CYAN := Color(0.45, 1.0, 1.05)
const MAGENTA := Color(1.0, 0.38, 0.78)
const GOLD := Color(1.0, 0.82, 0.24)

static var _blocking := false

var _dossiers: Array[StageDossier] = []
var _layout: Dictionary = {}
var _index := 0
var _time := 0.0
var _fade := 1.0
var _deny := 0.0
var _stars: PackedVector2Array = PackedVector2Array()

var _frame: Control
var _image: TextureRect
var _locked: Label
var _copy: Control
var _region: Label
var _flavor: Label
var _threat: Label
var _hazards: Label
var _boss: Label
var _enemies: Label
var _heading: Label
var _difficulty: Label
var _hint: Label
var _back: Button
var _launch: Button


static func is_blocking() -> bool:
	return _blocking


static func is_open_shortcut(event: InputEvent) -> bool:
	if not event.is_pressed() or event.is_echo():
		return false
	var key := event as InputEventKey
	if key != null:
		return key.keycode == KEY_S or key.physical_keycode == KEY_S
	var joy := event as InputEventJoypadButton
	return joy != null and joy.button_index == JOY_BUTTON_LEFT_SHOULDER


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	_dossiers = StageDossier.roster()
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	for _i in 48:
		_stars.append(Vector2(rng.randf(), rng.randf()))
	_build()
	visible = false
	set_process(true)


func is_open() -> bool:
	return visible


func can_launch() -> bool:
	return _index >= 0 and _index < _dossiers.size() and _dossiers[_index].selectable


func open() -> void:
	var parent := get_parent()
	if parent != null:
		parent.move_child(self, parent.get_child_count() - 1)
	visible = true
	_blocking = true
	_index = 0
	_fade = 1.0
	_deny = 0.0
	_apply_layout()
	_show_selection()


func close() -> void:
	if not visible and not _blocking:
		return
	visible = false
	_blocking = false
	closed.emit()


func select_index(index: int, play_sound: bool = false) -> void:
	if _dossiers.is_empty():
		return
	var next := posmod(index, _dossiers.size())
	if next == _index and _fade > 0.95:
		return
	_index = next
	_fade = 0.25
	if play_sound:
		EventBus.sound_requested.emit("ui_move", 0.92)
	_show_selection()


func confirm_selection() -> void:
	if not can_launch():
		_deny = 0.45
		EventBus.sound_requested.emit("ui_move", 0.5)
		return
	var number := _dossiers[_index].stage_number
	EventBus.sound_requested.emit("ui_confirm", 1.05)
	close()
	launch_requested.emit(number)


func _exit_tree() -> void:
	if _blocking:
		_blocking = false


func _process(delta: float) -> void:
	if not visible:
		return
	_time += delta
	_fade = minf(1.0, _fade + delta * 5.0)
	_deny = maxf(0.0, _deny - delta)
	if _copy != null:
		_copy.modulate.a = _fade
	if _image != null:
		_image.position = Vector2(sin(_time * 0.65) * 6.0, cos(_time * 0.45) * 4.0)
	if _difficulty != null:
		var diff := "DIFFICULTY  " + DifficultyLevel.label(Settings.instance().difficulty)
		if _difficulty.text != diff:
			_difficulty.text = diff
	queue_redraw()


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED and _copy != null and is_inside_tree() and size.x > 32.0:
		_apply_layout()
		if visible:
			_show_selection()


func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventMouseMotion or event is InputEventMouseButton:
		return
	if event is InputEventJoypadMotion or not event.is_pressed() or event.is_echo():
		get_viewport().set_input_as_handled()
		return
	var key := event as InputEventKey
	var joy := event as InputEventJoypadButton
	if key != null and key.keycode >= KEY_1 and key.keycode <= KEY_4:
		select_index(key.keycode - KEY_1, true)
	elif key != null and (key.keycode == KEY_BRACKETLEFT or key.physical_keycode == KEY_BRACKETLEFT):
		_cycle_difficulty(-1)
	elif key != null and (key.keycode == KEY_BRACKETRIGHT or key.physical_keycode == KEY_BRACKETRIGHT):
		_cycle_difficulty(1)
	elif event.is_action_pressed("ui_up") or event.is_action_pressed("move_up") or event.is_action_pressed("ui_left") or event.is_action_pressed("move_left"):
		select_index(_index - 1, true)
	elif event.is_action_pressed("ui_down") or event.is_action_pressed("move_down") or event.is_action_pressed("ui_right") or event.is_action_pressed("move_right"):
		select_index(_index + 1, true)
	elif event.is_action_pressed("confirm") or (joy != null and joy.button_index == JOY_BUTTON_A):
		confirm_selection()
	elif event.is_action_pressed("pause") or (joy != null and joy.button_index == JOY_BUTTON_B):
		close()
	get_viewport().set_input_as_handled()


func _gui_input(event: InputEvent) -> void:
	var mb := event as InputEventMouseButton
	if mb == null or not mb.pressed or mb.button_index != MOUSE_BUTTON_LEFT:
		return
	var cards: Array = _layout.get("cards", [])
	for i in cards.size():
		var rect: Rect2 = cards[i]
		if not rect.has_point(mb.position):
			continue
		if i == _index:
			confirm_selection()
		else:
			select_index(i, true)
		accept_event()
		return


func _cycle_difficulty(direction: int) -> void:
	var title := get_parent() as TitleScreen
	if title != null and title.options_panel != null:
		title.options_panel.cycle_difficulty(direction)
	else:
		var settings := Settings.instance()
		settings.difficulty = posmod(settings.difficulty + direction, DifficultyLevel.COUNT)
		settings.save()
	if _difficulty != null:
		_difficulty.text = "DIFFICULTY  " + DifficultyLevel.label(Settings.instance().difficulty)


func _build() -> void:
	_frame = Control.new()
	_frame.name = "PreviewFrame"
	_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_frame.clip_contents = true
	add_child(_frame)
	_image = TextureRect.new()
	_image.name = "PreviewImage"
	_image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_frame.add_child(_image)
	_locked = _make_label("LockedMark", DISPLAY_FONT, 42, GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	_locked.text = "???"
	_locked.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_frame.add_child(_locked)
	_copy = Control.new()
	_copy.name = "Copy"
	_copy.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_copy)
	_region = _bind(_copy, "Region", DISPLAY_FONT, 26, CYAN)
	_flavor = _bind(_copy, "Flavor", BODY_FONT, 15, Color(0.82, 0.86, 0.95))
	_threat = _bind(_copy, "Threat", DISPLAY_FONT, 16, GOLD)
	_hazards = _bind(_copy, "Hazards", BODY_FONT, 14, Color(0.78, 0.9, 0.95))
	_boss = _bind(_copy, "Boss", BODY_FONT, 14, Color(1.0, 0.78, 0.9))
	_enemies = _bind(_copy, "Enemies", BODY_FONT, 14, Color(0.75, 0.95, 1.0))
	_heading = _make_label("Heading", DISPLAY_FONT, 28, CYAN, HORIZONTAL_ALIGNMENT_CENTER)
	_heading.text = "STAGE SELECT"
	_heading.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	add_child(_heading)
	_difficulty = _make_label("Difficulty", DISPLAY_FONT, 14, GOLD, HORIZONTAL_ALIGNMENT_RIGHT)
	_difficulty.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	add_child(_difficulty)
	_hint = _make_label("Hint", BODY_FONT, 13, Color(0.6, 0.66, 0.82), HORIZONTAL_ALIGNMENT_LEFT)
	_hint.text = "Arrows move    1-4 jump    Enter launch    [ ] difficulty    Esc back"
	_hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	add_child(_hint)
	_back = _chrome("BackButton", "BACK", Color(0.08, 0.1, 0.16, 0.95), Color(MAGENTA, 0.85))
	_back.pressed.connect(close)
	_launch = _chrome("LaunchButton", "LAUNCH", Color(0.05, 0.14, 0.16, 0.96), CYAN)
	_launch.pressed.connect(confirm_selection)


func _bind(parent: Control, node_name: String, font: Font, font_px: int, color: Color) -> Label:
	var label := _make_label(node_name, font, font_px, color, HORIZONTAL_ALIGNMENT_LEFT)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.clip_text = true
	label.add_theme_constant_override("line_spacing", 0)
	label.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	parent.add_child(label)
	return label


func _make_label(node_name: String, font: Font, font_px: int, color: Color, align: HorizontalAlignment) -> Label:
	var label := Label.new()
	label.name = node_name
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.horizontal_alignment = align
	label.clip_text = true
	label.add_theme_font_override("font", font)
	label.add_theme_font_size_override("font_size", font_px)
	label.add_theme_color_override("font_color", color)
	return label


func _chrome(node_name: String, text: String, fill: Color, border: Color) -> Button:
	var button := Button.new()
	button.name = node_name
	button.text = text
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_font_override("font", DISPLAY_FONT)
	button.add_theme_font_size_override("font_size", 16)
	button.add_theme_color_override("font_color", Color.WHITE)
	for state_name in ["normal", "hover", "pressed", "disabled"]:
		var box := StyleBoxFlat.new()
		box.bg_color = fill if state_name != "disabled" else Color(fill, 0.45)
		box.border_color = border if state_name != "disabled" else Color(border, 0.35)
		box.set_border_width_all(2)
		box.set_corner_radius_all(8)
		box.content_margin_left = 8
		box.content_margin_right = 8
		box.content_margin_top = 2
		box.content_margin_bottom = 2
		button.add_theme_stylebox_override(state_name, box)
	add_child(button)
	return button


func _apply_layout() -> void:
	if _copy == null or size.x < 32.0 or size.y < 32.0:
		return
	_layout = StageSelectLayout.rects(size)
	_copy.position = Vector2.ZERO
	_copy.size = size
	_place(_heading, _rect("heading"))
	_place(_difficulty, _rect("difficulty"))
	_place(_hint, _rect("hint"))
	_place(_back, _rect("back"))
	_place(_launch, _rect("launch"))
	var preview := _rect("preview")
	_frame.position = preview.position
	_frame.size = preview.size
	_image.size = preview.size + Vector2(16, 12)
	_locked.position = Vector2.ZERO
	_locked.size = preview.size
	_fit_label(_heading, 28)
	_fit_label(_difficulty, 14)
	_fit_label(_hint, 13)


func _show_selection() -> void:
	if _index < 0 or _index >= _dossiers.size():
		return
	_apply_layout()
	var card := _dossiers[_index]
	var copy: Dictionary = card.presented()
	_launch.text = String(copy["launch"])
	_launch.disabled = not card.selectable
	_locked.visible = not card.selectable
	# Width has to be set before the text. An autowrap label shaped at width 0
	# reports a huge minimum height, and Control refuses to shrink below it.
	_fill(_region, String(copy["region"]), "region", 26)
	_fill(_flavor, String(copy["flavor"]), "flavor", 15)
	_fill(_threat, String(copy["threat"]), "threat", 16)
	_fill(_hazards, String(copy["hazards"]), "hazards", 14)
	_fill(_boss, String(copy["boss"]), "boss", 14)
	_fill(_enemies, String(copy["enemies"]), "enemies", 14)
	_image.texture = StageSelectDraw.thumb(card)
	_image.modulate = Color(0.22, 0.16, 0.28) if not card.selectable else Color.WHITE


func _place(node: Control, rect: Rect2) -> void:
	node.position = rect.position
	node.size = rect.size


func _fill(label: Label, text: String, key: String, max_px: int) -> void:
	var rect := _rect(key)
	label.text = ""
	label.add_theme_font_size_override("font_size", max_px)
	_place(label, rect)
	label.text = text
	_fit_label(label, max_px, rect.size)
	_place(label, rect)


func _rect(key: String) -> Rect2:
	return _layout.get(key, Rect2()) as Rect2


func _fit_label(label: Label, max_px: int, box: Vector2 = Vector2.ZERO) -> void:
	var width := box.x if box.x > 8.0 else label.size.x
	var limit := box.y if box.y > 1.0 else label.size.y
	if label == null or width < 8.0:
		return
	var font := label.get_theme_font("font")
	var px := max_px
	var wrapped := label.autowrap_mode != TextServer.AUTOWRAP_OFF
	while px > 10:
		label.add_theme_font_size_override("font_size", px)
		var measured := font.get_multiline_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, width, px)
		var wide := font.get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		if measured.y <= limit + 1.0 and label.get_minimum_size().y <= limit + 1.0 and (wrapped or wide <= width + 1.0):
			return
		px -= 1
	label.add_theme_font_size_override("font_size", px)


func _draw() -> void:
	if size.x < 32.0:
		return
	StageSelectDraw.paint(self, size, _time, _stars, _layout, _dossiers, _index, _deny)
