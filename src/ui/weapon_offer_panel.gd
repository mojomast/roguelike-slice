class_name WeaponOfferPanel
extends Control
## Real weapon-acquisition panel for the opening choice and later sector
## drafts. Built in code so it adds no scene or data file. It only shows the
## policy's catalog entries and emits equip/keep/slot intents; RunController or
## WI-ACCESS performs the build/save mutation.
##
## Opening mode offers three primary choices plus an explicit KEEP STANDARD GUN
## action. Recurring mode offers one primary or missile-secondary acquisition
## plus an explicit SKIP WEAPON OFFER action. The panel never presents a
## weapon as an UpgradeDef card and never adds a purchase step.

signal selection_changed(weapon_id: StringName)
signal slot_changed(slot: int)
signal equip_requested(weapon_id: StringName, slot: int)
signal keep_requested

const DISPLAY_FONT := preload("res://assets/fonts/Bungee-Regular.ttf")
const MODE_OPENING: StringName = &"opening"
const MODE_RECURRING: StringName = &"recurring"
const SLOT_NAMES: Array[String] = ["A", "B"]
const KEEP_OPENING_TEXT := "KEEP STANDARD GUN"
const KEEP_RECURRING_TEXT := "SKIP WEAPON OFFER"

var title_label: Label = null
var hint_label: Label = null
var cards_box: HBoxContainer = null
var detail_label: Label = null
var slot_button: Button = null
var equip_button: Button = null
var keep_button: Button = null

var _built := false
var _opened := false
var _locked := false
var _mode: StringName = MODE_OPENING
var _entries: Array[WeaponOfferCatalog.Entry] = []
var _cards: Array[Button] = []
var _focusables: Array[Control] = []
var _focus_index := 0
var _selected := -1
var _slot := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_NONE
	_build()
	if not _opened:
		visible = false


func open_opening(entries: Array[WeaponOfferCatalog.Entry], slot: int = 0) -> void:
	_ensure_built()
	_entries.clear()
	for entry: WeaponOfferCatalog.Entry in entries:
		if entry != null:
			_entries.append(entry)
	_mode = MODE_OPENING
	_open(slot)


func open_recurring(entry: WeaponOfferCatalog.Entry, slot: int = 0) -> void:
	_ensure_built()
	_entries.clear()
	if entry != null:
		_entries.append(entry)
	_mode = MODE_RECURRING
	_open(slot)


func is_open() -> bool:
	return visible and not _locked


func is_locked() -> bool:
	return _locked


func current_offer() -> Array[WeaponOfferCatalog.Entry]:
	var out: Array[WeaponOfferCatalog.Entry] = []
	for entry: WeaponOfferCatalog.Entry in _entries:
		out.append(entry)
	return out


func selected_entry() -> WeaponOfferCatalog.Entry:
	if _selected < 0 or _selected >= _entries.size():
		return null
	return _entries[_selected]


func selected_index() -> int:
	return _selected


func destination_slot() -> int:
	return _slot


func card_buttons() -> Array[Button]:
	var out: Array[Button] = []
	for card: Button in _cards:
		out.append(card)
	return out


func select_weapon(index: int) -> bool:
	if _locked or index < 0 or index >= _entries.size():
		return false
	if index == _selected:
		return true
	_select_index(index, true)
	return true


## Returns false only when locked or invalid; selecting the current slot is a
## successful no-op.
func set_slot(slot: int) -> bool:
	if _locked or slot < 0 or slot >= SLOT_NAMES.size():
		return false
	if slot == _slot:
		return true
	_slot = slot
	_refresh_all()
	slot_changed.emit(_slot)
	return true


func toggle_slot() -> bool:
	return set_slot(1 - _slot)


func equip_selected() -> bool:
	if _locked:
		return false
	var entry := selected_entry()
	if entry == null:
		return false
	var weapon_id := entry.weapon_id
	var slot := _slot
	_finish()
	equip_requested.emit(weapon_id, slot)
	return true


func request_keep() -> bool:
	if _locked:
		return false
	_finish()
	keep_requested.emit()
	return true


func _open(slot: int) -> void:
	_slot = clampi(slot, 0, SLOT_NAMES.size() - 1)
	_selected = 0 if not _entries.is_empty() else -1
	_locked = false
	_opened = true
	_rebuild_cards()
	visible = true
	_refresh_all()
	_focus_control(0)


func _finish() -> void:
	_locked = true
	visible = false
	for control: Control in _focusables:
		if control != null and control.is_inside_tree():
			control.release_focus()


func _ensure_built() -> void:
	if not _built:
		_build()


func _build() -> void:
	if _built:
		return
	_built = true
	var dim := ColorRect.new()
	dim.name = "Dim"
	dim.color = Color(0.01, 0.015, 0.04, 0.88)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(dim)
	var center := CenterContainer.new()
	center.name = "Center"
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	var panel := PanelContainer.new()
	panel.name = "Panel"
	panel.custom_minimum_size = Vector2(1080, 0)
	center.add_child(panel)
	var column := VBoxContainer.new()
	column.name = "Column"
	column.add_theme_constant_override("separation", 14)
	panel.add_child(column)
	title_label = _label("", 32, Palette.PLAYER)
	title_label.name = "Title"
	title_label.add_theme_font_override("font", DISPLAY_FONT)
	column.add_child(title_label)
	hint_label = _label("", 14, Palette.TEXT_DIM)
	hint_label.name = "Hint"
	hint_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(hint_label)
	cards_box = HBoxContainer.new()
	cards_box.name = "Cards"
	cards_box.alignment = BoxContainer.ALIGNMENT_CENTER
	cards_box.add_theme_constant_override("separation", 18)
	column.add_child(cards_box)
	detail_label = _label("", 16, Palette.TEXT)
	detail_label.name = "Detail"
	detail_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	detail_label.custom_minimum_size = Vector2(940, 62)
	column.add_child(detail_label)
	var actions := HBoxContainer.new()
	actions.name = "Actions"
	actions.alignment = BoxContainer.ALIGNMENT_CENTER
	actions.add_theme_constant_override("separation", 14)
	column.add_child(actions)
	slot_button = _button("", Vector2(250, 46), 15)
	slot_button.name = "SlotButton"
	slot_button.pressed.connect(toggle_slot)
	actions.add_child(slot_button)
	equip_button = _button("", Vector2(310, 46), 16)
	equip_button.name = "EquipButton"
	equip_button.pressed.connect(equip_selected)
	actions.add_child(equip_button)
	keep_button = _button("", Vector2(250, 46), 16)
	keep_button.name = "KeepButton"
	keep_button.pressed.connect(request_keep)
	actions.add_child(keep_button)
	_rebuild_focusables()


func _rebuild_cards() -> void:
	for child: Node in cards_box.get_children():
		cards_box.remove_child(child)
		child.queue_free()
	_cards.clear()
	for i in _entries.size():
		var entry: WeaponOfferCatalog.Entry = _entries[i]
		var card := _button("[%d]  %s\n%s" % [i + 1, entry.display_name, entry.role],
			Vector2(300, 146), 18)
		card.name = "WeaponCard%d" % i
		card.tooltip_text = entry.description
		card.pressed.connect(_on_card_pressed.bind(i))
		card.focus_entered.connect(_on_card_focus.bind(i))
		cards_box.add_child(card)
		_cards.append(card)
	_rebuild_focusables()


func _rebuild_focusables() -> void:
	_focusables.clear()
	for card: Button in _cards:
		_focusables.append(card)
	if slot_button != null:
		_focusables.append(slot_button)
	if equip_button != null:
		_focusables.append(equip_button)
	if keep_button != null:
		_focusables.append(keep_button)


func _refresh_all() -> void:
	if not _built:
		return
	title_label.text = "CHOOSE AN OPENING WEAPON" if _mode == MODE_OPENING \
		else "WEAPON ACQUISITION"
	if _mode == MODE_OPENING:
		hint_label.text = "Pick one actual weapon to equip now — no card or purchase needed.\n1 / 2 / 3 pick · arrows focus · Enter / A activate · Tab / L3 destination A/B · K / B keep standard"
		keep_button.text = KEEP_OPENING_TEXT
	else:
		hint_label.text = "A real weapon acquisition — not an upgrade card. Equip it immediately or skip it.\n1 / 2 / 3 pick · arrows focus · Enter / A activate · Tab / L3 destination A/B · K / B skip weapon"
		keep_button.text = KEEP_RECURRING_TEXT
	slot_button.text = "DESTINATION: SLOT %s  (Tab / L3)" % _slot_letter()
	slot_button.disabled = _locked
	keep_button.disabled = _locked
	var entry := selected_entry()
	if entry == null:
		detail_label.text = "No eligible weapon acquisitions remain."
		equip_button.text = "EQUIP"
		equip_button.disabled = true
	else:
		detail_label.text = "%s — %s\n%s\n%s" % [
			entry.display_name, entry.role, entry.description,
			entry.equip_text_for_slot(_slot),
		]
		equip_button.text = "EQUIP %s TO SLOT %s" % [
			entry.display_name.to_upper(), _slot_letter(),
		]
		equip_button.disabled = _locked
	for i in _cards.size():
		_style_card(_cards[i], _entries[i], i == _selected)


func _style_card(card: Button, entry: WeaponOfferCatalog.Entry, selected: bool) -> void:
	var accent: Color = Palette.PLAYER if entry.is_primary() else Palette.MISSILE
	if selected:
		accent = Palette.GOLD
	for state: String in ["normal", "hover", "pressed", "focus"]:
		var box := StyleBoxFlat.new()
		box.bg_color = Color(0.06, 0.07, 0.14, 0.97) if state == "normal" else Color(0.1, 0.13, 0.24, 1)
		box.border_color = accent if state != "normal" else Color(accent, 0.7)
		box.set_border_width_all(4 if selected else 2)
		box.set_corner_radius_all(12)
		card.add_theme_stylebox_override(state, box)
	card.add_theme_color_override("font_color", Palette.TEXT)
	card.add_theme_color_override("font_focus_color", Palette.GOLD)


func _label(text: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


func _button(text: String, min_size: Vector2, font_size: int) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = min_size
	button.focus_mode = Control.FOCUS_ALL
	button.add_theme_font_size_override("font_size", font_size)
	return button


func _slot_letter() -> String:
	return SLOT_NAMES[_slot]


func _select_index(index: int, emit_selection: bool) -> bool:
	if index < 0 or index >= _entries.size() or index == _selected:
		return false
	_selected = index
	_refresh_all()
	if emit_selection:
		selection_changed.emit(_entries[index].weapon_id)
	return true


func _on_card_pressed(index: int) -> void:
	if _locked:
		return
	select_weapon(index)
	_focus_control(_action_start_index() + 1)


func _on_card_focus(index: int) -> void:
	if _locked:
		return
	_focus_index = index
	_select_index(index, true)


func _action_start_index() -> int:
	return _cards.size()


func _focus_control(index: int) -> void:
	if _focusables.is_empty():
		return
	var next := clampi(index, 0, _focusables.size() - 1)
	_focus_index = next
	if next < _cards.size():
		_select_index(next, true)
	var control := _focusables[next]
	if control != null and control.is_inside_tree():
		control.grab_focus()


func _focus_owner_index() -> int:
	if _focusables.is_empty():
		return 0
	if is_inside_tree():
		var focus_owner := get_viewport().gui_get_focus_owner()
		if focus_owner != null:
			for i in _focusables.size():
				if _focusables[i] == focus_owner:
					return i
	return clampi(_focus_index, 0, _focusables.size() - 1)


func _move_horizontal(step: int) -> void:
	if _focusables.is_empty():
		return
	var index := _focus_owner_index()
	var card_count := _cards.size()
	if index < card_count:
		if card_count > 0:
			_focus_control(posmod(index + step, card_count))
		return
	var action_count := _focusables.size() - card_count
	if action_count > 0:
		_focus_control(card_count + posmod(index - card_count + step, action_count))


func _move_vertical(step: int) -> void:
	if _focusables.is_empty():
		return
	var index := _focus_owner_index()
	var card_count := _cards.size()
	if step > 0:
		if index < card_count:
			_focus_control(card_count + 1)
		elif index == card_count:
			_focus_control(card_count + 1)
		return
	if index >= card_count and card_count > 0:
		var target := _selected if _selected >= 0 and _selected < card_count else 0
		_focus_control(target)


func _activate_focused() -> void:
	var index := _focus_owner_index()
	var card_count := _cards.size()
	if index < card_count:
		select_weapon(index)
		_focus_control(card_count + 1)
		return
	match index - card_count:
		0:
			toggle_slot()
		1:
			equip_selected()
		2:
			request_keep()


func _pick_number(index: int) -> void:
	if index < 0 or index >= _entries.size():
		return
	select_weapon(index)
	_focus_control(_action_start_index() + 1)


func _input(event: InputEvent) -> void:
	if not visible or _locked:
		return
	if event is InputEventKey:
		var key_event := event as InputEventKey
		if key_event.echo:
			get_viewport().set_input_as_handled()
			return
		if not key_event.pressed:
			get_viewport().set_input_as_handled()
			return
		_handle_action(event, _key_of(key_event), JOY_BUTTON_INVALID)
		get_viewport().set_input_as_handled()
	elif event is InputEventJoypadButton:
		var pad_event := event as InputEventJoypadButton
		if not pad_event.pressed:
			get_viewport().set_input_as_handled()
			return
		_handle_action(event, KEY_NONE, pad_event.button_index)
		get_viewport().set_input_as_handled()
	elif event is InputEventAction:
		var action_event := event as InputEventAction
		if not action_event.pressed:
			get_viewport().set_input_as_handled()
			return
		_handle_action(event, KEY_NONE, JOY_BUTTON_INVALID)
		get_viewport().set_input_as_handled()
	elif event is InputEventJoypadMotion:
		get_viewport().set_input_as_handled()


func _handle_action(event: InputEvent, key: Key, pad_button: JoyButton) -> void:
	if _is_action(event, &"weapon_swap") or key == KEY_TAB \
			or pad_button == JOY_BUTTON_LEFT_STICK:
		toggle_slot()
		return
	if _is_action(event, &"pick_1") or key == KEY_1 or key == KEY_KP_1:
		_pick_number(0)
		return
	if _is_action(event, &"pick_2") or key == KEY_2 or key == KEY_KP_2:
		_pick_number(1)
		return
	if _is_action(event, &"pick_3") or key == KEY_3 or key == KEY_KP_3:
		_pick_number(2)
		return
	if key == KEY_K or pad_button == JOY_BUTTON_B:
		request_keep()
		return
	if _is_action(event, &"ui_left") or key == KEY_LEFT \
			or pad_button == JOY_BUTTON_DPAD_LEFT:
		_move_horizontal(-1)
		return
	if _is_action(event, &"ui_right") or key == KEY_RIGHT \
			or pad_button == JOY_BUTTON_DPAD_RIGHT:
		_move_horizontal(1)
		return
	if _is_action(event, &"ui_up") or key == KEY_UP or pad_button == JOY_BUTTON_DPAD_UP:
		_move_vertical(-1)
		return
	if _is_action(event, &"ui_down") or key == KEY_DOWN or pad_button == JOY_BUTTON_DPAD_DOWN:
		_move_vertical(1)
		return
	if _is_action(event, &"ui_accept") or _is_action(event, &"confirm") \
			or key == KEY_ENTER or key == KEY_KP_ENTER or key == KEY_SPACE \
			or pad_button == JOY_BUTTON_A:
		_activate_focused()


static func _key_of(event: InputEventKey) -> Key:
	var code: Key = event.physical_keycode
	if code == KEY_NONE:
		code = event.keycode
	return code


static func _is_action(event: InputEvent, action: StringName) -> bool:
	if event is InputEventAction:
		var action_event := event as InputEventAction
		return action_event.pressed and action_event.action == action
	if not InputMap.has_action(action):
		return false
	return event.is_action_pressed(action)
