class_name StageSelectScreen
extends Control
## Full-screen stage select. Regions 1-4 launch a wrapping campaign. Region 5
## stays classified. Briefing, recon, and boss share the detail panel as tabs.

signal launch_requested(stage_number: int)
signal closed

const DISPLAY_FONT := preload("res://assets/fonts/Bungee-Regular.ttf")
const BODY_FONT := preload("res://assets/fonts/ChakraPetch-SemiBold.ttf")
const CYAN := Color(0.45, 1.0, 1.05)
const MAGENTA := Color(1.0, 0.38, 0.78)
const GOLD := Color(1.0, 0.82, 0.24)
const TAB_NAMES: PackedStringArray = ["BRIEFING", "RECON", "BOSS"]

static var _blocking := false

var _dossiers: Array[StageDossier] = []
var _layout: Dictionary = {}
var _index := 0
var _tab := 0
var _time := 0.0
var _fade := 1.0
var _deny := 0.0
var _stars: PackedVector2Array = PackedVector2Array()

var _frame: Control
var _image: TextureRect
var _overlay: StageSelectOverlay
var _copy: StageSelectCopy
var _tabs: Array[Button] = []
var _heading: Label
var _difficulty: Label
var _hint: Label
var _back: Button
var _launch: Button
var _practice_button: Button
var _practice_menu: PracticeMenu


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


func tab_index() -> int:
	return _tab


func open() -> void:
	var parent := get_parent()
	if parent != null:
		parent.move_child(self, parent.get_child_count() - 1)
	visible = true
	_blocking = true
	_index = 0
	_tab = 0
	_fade = 1.0
	_deny = 0.0
	_apply_layout()
	_show_selection()


func close() -> void:
	if _practice_menu != null:
		_practice_menu.hide()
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


func set_tab(index: int) -> void:
	var next := posmod(index, TAB_NAMES.size())
	if next == _tab:
		_apply_tab()
		return
	_tab = next
	EventBus.sound_requested.emit("ui_move", 1.0)
	_apply_tab()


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
	if _overlay != null:
		_overlay.time = _time
		_overlay.tab = _tab
		_overlay.queue_redraw()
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
	if _practice_menu.visible:
		_practice_menu.handle(event)
		get_viewport().set_input_as_handled()
		return
	if event is InputEventJoypadMotion or not event.is_pressed() or event.is_echo():
		get_viewport().set_input_as_handled()
		return
	var key := event as InputEventKey
	var joy := event as InputEventJoypadButton
	if (key != null and key.keycode == KEY_B) or (joy != null and joy.button_index == JOY_BUTTON_X):
		_open_practice()
	elif key != null and key.keycode >= KEY_1 and key.keycode <= KEY_4:
		select_index(key.keycode - KEY_1, true)
	elif key != null and (key.keycode == KEY_BRACKETLEFT or key.physical_keycode == KEY_BRACKETLEFT):
		_cycle_difficulty(-1)
	elif key != null and (key.keycode == KEY_BRACKETRIGHT or key.physical_keycode == KEY_BRACKETRIGHT):
		_cycle_difficulty(1)
	elif _tab_key(key, joy, -1):
		set_tab(_tab - 1)
	elif _tab_key(key, joy, 1):
		set_tab(_tab + 1)
	elif event.is_action_pressed("ui_up") or event.is_action_pressed("move_up") or event.is_action_pressed("ui_left") or event.is_action_pressed("move_left"):
		select_index(_index - 1, true)
	elif event.is_action_pressed("ui_down") or event.is_action_pressed("move_down") or event.is_action_pressed("ui_right") or event.is_action_pressed("move_right"):
		select_index(_index + 1, true)
	elif event.is_action_pressed("confirm") or (joy != null and joy.button_index == JOY_BUTTON_A):
		confirm_selection()
	elif event.is_action_pressed("pause") or (joy != null and joy.button_index == JOY_BUTTON_B):
		close()
	get_viewport().set_input_as_handled()


func _tab_key(key: InputEventKey, joy: InputEventJoypadButton, direction: int) -> bool:
	if direction < 0:
		if key != null and (key.keycode == KEY_Q or key.physical_keycode == KEY_Q):
			return true
		return joy != null and joy.button_index == JOY_BUTTON_LEFT_SHOULDER
	if key != null and (key.keycode == KEY_E or key.physical_keycode == KEY_E):
		return true
	return joy != null and joy.button_index == JOY_BUTTON_RIGHT_SHOULDER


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
	_copy = StageSelectCopy.new()
	add_child(_copy)
	for i in TAB_NAMES.size():
		var button := _chrome("Tab%d" % i, TAB_NAMES[i], Color(0.05, 0.08, 0.12, 0.92), Color(CYAN, 0.45))
		var tab_index := i
		button.pressed.connect(func() -> void: set_tab(tab_index))
		_tabs.append(button)
	_heading = _make_label("Heading", DISPLAY_FONT, 28, CYAN, HORIZONTAL_ALIGNMENT_CENTER)
	_heading.text = "STAGE SELECT"
	_heading.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	add_child(_heading)
	_difficulty = _make_label("Difficulty", DISPLAY_FONT, 14, GOLD, HORIZONTAL_ALIGNMENT_RIGHT)
	_difficulty.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	add_child(_difficulty)
	_hint = _make_label("Hint", BODY_FONT, 13, Color(0.6, 0.66, 0.82), HORIZONTAL_ALIGNMENT_LEFT)
	_hint.text = "Arrows move   1-4 jump   Q/E or LB/RB tabs   Enter launch   Esc back"
	_hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	add_child(_hint)
	_back = _chrome("BackButton", "BACK", Color(0.08, 0.1, 0.16, 0.95), Color(MAGENTA, 0.85))
	_back.pressed.connect(close)
	_launch = _chrome("LaunchButton", "LAUNCH", Color(0.05, 0.14, 0.16, 0.96), CYAN)
	_launch.pressed.connect(confirm_selection)
	_overlay = StageSelectOverlay.new()
	_overlay.name = "Overlay"
	add_child(_overlay)
	_practice_button = _chrome("PracticeButton", "B  BOSS PRACTICE", Color(0.08, 0.1, 0.16), GOLD)
	_practice_button.pressed.connect(_open_practice)
	_practice_menu = PracticeMenu.new()
	_practice_menu.launched.connect(close)
	add_child(_practice_menu)


func _open_practice() -> void:
	var title := get_parent() as TitleScreen
	if title != null:
		_practice_menu.open(title._run_controller())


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
	button.add_theme_font_size_override("font_size", 13)
	button.add_theme_color_override("font_color", Color.WHITE)
	_style_button(button, fill, border, false)
	add_child(button)
	return button


func _style_button(button: Button, fill: Color, border: Color, active: bool) -> void:
	for state_name in ["normal", "hover", "pressed", "disabled"]:
		var box := StyleBoxFlat.new()
		box.bg_color = Color(fill, 0.95) if active else fill
		if state_name == "disabled":
			box.bg_color = Color(fill, 0.45)
		box.border_color = GOLD if active else border
		box.set_border_width_all(2)
		box.set_corner_radius_all(6)
		box.content_margin_left = 6
		box.content_margin_right = 6
		box.content_margin_top = 1
		box.content_margin_bottom = 1
		button.add_theme_stylebox_override(state_name, box)


func _apply_layout() -> void:
	if _copy == null or size.x < 32.0 or size.y < 32.0:
		return
	_layout = StageSelectLayout.rects(size)
	_copy.position = Vector2.ZERO
	_copy.size = size
	_overlay.position = Vector2.ZERO
	_overlay.size = size
	_overlay.layout = _layout
	_place(_heading, _rect("heading"))
	_place(_difficulty, _rect("difficulty"))
	var hint := _rect("hint")
	hint.size.x -= 188.0
	_place(_hint, hint)
	_place(_practice_button, Rect2(hint.end.x + 4.0, hint.position.y + 2.0, 184.0, hint.size.y - 4.0))
	_place(_back, _rect("back"))
	_place(_launch, _rect("launch"))
	var tabs := _rect("tabs")
	var tab_w := tabs.size.x / float(TAB_NAMES.size())
	for i in _tabs.size():
		_place(_tabs[i], Rect2(tabs.position + Vector2(tab_w * float(i), 0), Vector2(tab_w - 6.0, tabs.size.y)))
	var preview := _rect("preview")
	_frame.position = preview.position
	_frame.size = preview.size
	_image.size = preview.size + Vector2(16, 12)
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
	_copy.show_card(card, _layout, _tab)
	_image.texture = StageSelectDraw.thumb(card)
	_image.modulate = Color(0.16, 0.12, 0.2) if not card.selectable else Color.WHITE
	_overlay.card = card
	_overlay.layout = _layout
	_overlay.tab = _tab
	_apply_tab()


func _apply_tab() -> void:
	if _copy != null:
		_copy.apply_tab(_tab)
	for i in _tabs.size():
		_style_button(_tabs[i], Color(0.05, 0.1, 0.14, 0.95) if i == _tab else Color(0.04, 0.05, 0.08, 0.9),
			Color(CYAN, 0.9) if i == _tab else Color(CYAN, 0.35), i == _tab)
	if _overlay != null:
		_overlay.tab = _tab
		_overlay.queue_redraw()


func _place(node: Control, rect: Rect2) -> void:
	node.position = rect.position
	node.size = rect.size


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
