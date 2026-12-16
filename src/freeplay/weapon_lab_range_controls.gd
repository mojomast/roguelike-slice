class_name WeaponLabRangeControls
extends VBoxContainer
## Range intents only; the session owns real enemy and damage-view lifetime.

signal spawn_requested(enemy_id: StringName, count: int, stationary: bool)
signal clear_requested
signal damage_numbers_changed(enabled: bool)

const COUNTS: Array[int] = [1, 3, 5]
var enemy_picker: OptionButton
var stationary := true
var damage_enabled := true
var count_index := 0
var _buttons: Dictionary = {}
var _status: Label
var _entries: Array[Dictionary] = []


func _init() -> void:
	add_theme_constant_override("separation", 7)
	var title := Label.new()
	title.text = "RANGE  /  SPAWN ENEMIES"
	title.add_theme_color_override("font_color", Palette.GOLD)
	title.add_theme_font_size_override("font_size", 15)
	add_child(title)
	var choice_row := HBoxContainer.new()
	choice_row.add_theme_constant_override("separation", 8)
	add_child(choice_row)
	enemy_picker = OptionButton.new()
	enemy_picker.custom_minimum_size = Vector2(0, 34)
	enemy_picker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	enemy_picker.fit_to_longest_item = false
	enemy_picker.add_theme_font_size_override("font_size", 14)
	var popup := enemy_picker.get_popup()
	popup.max_size = Vector2i(600, 480)
	popup.add_theme_font_size_override("font_size", 14)
	popup.add_theme_color_override("font_color", Palette.TEXT)
	popup.add_theme_color_override("font_hover_color", Palette.GOLD)
	var popup_style := StyleBoxFlat.new()
	popup_style.bg_color = Palette.BG.lightened(0.035)
	popup_style.border_color = Palette.PLAYER.darkened(0.35)
	popup_style.set_border_width_all(1)
	popup_style.set_content_margin_all(8.0)
	popup.add_theme_stylebox_override("panel", popup_style)
	enemy_picker.clip_text = true
	enemy_picker.tooltip_text = "Production enemy type to spawn in the range"
	choice_row.add_child(enemy_picker)
	_buttons["enemy"] = enemy_picker
	_entries = WeaponLabSpawner.catalog()
	for entry in _entries:
		enemy_picker.add_item(String(entry.display_name))
		enemy_picker.set_item_metadata(enemy_picker.item_count - 1, entry.id)
	enemy_picker.disabled = _entries.is_empty()
	_make_button(choice_row, "count", "COUNT: 1", _cycle_count, 112)
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 8)
	add_child(actions)
	_make_button(actions, "mode", "MODE: STATIONARY", _toggle_mode, 176)
	_make_button(actions, "spawn", "SPAWN", _spawn, 90)
	_make_button(actions, "clear", "CLEAR ENEMIES", func() -> void: clear_requested.emit(), 142)
	_make_button(actions, "damage", "DAMAGE: ON", _toggle_damage, 132)
	_status = Label.new()
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.add_theme_font_size_override("font_size", 12)
	_status.add_theme_color_override("font_color", Palette.TEXT_DIM)
	add_child(_status)
	set_live_count(0)


func _make_button(row: Node, key: String, text: String, callback: Callable, width: float) -> void:
	var control := Button.new()
	control.text = text
	control.custom_minimum_size = Vector2(width, 34)
	control.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	control.add_theme_font_size_override("font_size", 12)
	control.pressed.connect(callback)
	row.add_child(control)
	_buttons[key] = control


func button(key: String) -> Button:
	return _buttons.get(key) as Button


func focus_buttons() -> Array[Button]:
	var out: Array[Button] = []
	for key in ["enemy", "count", "mode", "spawn", "clear", "damage"]:
		out.append(button(key))
	return out


func dropdown_open() -> bool:
	return enemy_picker.get_popup().visible


func close_dropdown() -> void:
	enemy_picker.get_popup().hide()


func selected_enemy() -> StringName:
	if enemy_picker.selected < 0:
		return &""
	return StringName(enemy_picker.get_selected_metadata())


func select_enemy(id: StringName) -> bool:
	for i in enemy_picker.item_count:
		if StringName(enemy_picker.get_item_metadata(i)) == id:
			enemy_picker.select(i)
			return true
	return false


func set_live_count(count: int) -> void:
	_status.text = "%d / %d custom enemies · Spawn opens an empty range. Close to test your weapon." % [count, WeaponLabSpawner.MAX_ENEMIES]


func set_damage_enabled(enabled: bool) -> void:
	damage_enabled = enabled
	button("damage").text = "DAMAGE: " + ("ON" if enabled else "OFF")


func _cycle_count() -> void:
	count_index = (count_index + 1) % COUNTS.size()
	button("count").text = "COUNT: %d" % COUNTS[count_index]


func _toggle_mode() -> void:
	stationary = not stationary
	button("mode").text = "MODE: " + ("STATIONARY" if stationary else "NORMAL")


func _toggle_damage() -> void:
	set_damage_enabled(not damage_enabled)
	damage_numbers_changed.emit(damage_enabled)


func _spawn() -> void:
	if selected_enemy() != &"":
		spawn_requested.emit(selected_enemy(), COUNTS[count_index], stationary)
