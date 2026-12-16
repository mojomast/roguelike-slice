class_name WeaponLabBuildEditor
extends Control
## One-slot picker for the Weapon Lab. Shows a field button per editable part
## and opens an inline, keyboard/pad/mouse option list ("dropdown") for it.
## Edits mutate only the pending BuildConfig draft passed by the panel.

signal changed
signal field_focused(field: StringName)
signal dropdown_opened(field: StringName)
signal dropdown_closed
signal randomize_requested

const DISPLAY_FONT := preload("res://assets/fonts/Bungee-Regular.ttf")
const BASE_FIELDS: Array[StringName] = [
	&"primary", &"missile", &"absorbed", &"infused", &"weave", &"upgrades",
]
const FIELD_LABELS := {
	&"primary": "PRIMARY",
	&"missile": "MISSILE",
	&"absorbed": "FUSED GUNS",
	&"infused": "ESSENCES",
	&"weave": "WEAVE LAYERS",
	&"upgrades": "UPGRADE CARDS",
	&"archetype": "ARCHETYPE",
	&"evolution": "EVOLUTION",
}
const MULTI_FIELDS: Array[StringName] = [&"absorbed", &"infused", &"weave", &"upgrades"]
const OPTION_H := 30.0

var draft: WeaponLabConfig.BuildConfig
var slot := 0
var locks: Dictionary = {}
var randomize_button: Button

var _fields: Array[StringName] = []
var _row_buttons: Dictionary = {}
var _lock_buttons: Dictionary = {}
var _rows_box: VBoxContainer
var _scroll: ScrollContainer
var _title: Label
var _hint: Label
var _info: Label
var _bg: Panel
var _dropdown_root: Control
var _dropdown_backdrop: ColorRect
var _dropdown_panel: Panel
var _dropdown_title: Label
var _dropdown_scroll: ScrollContainer
var _dropdown_list: VBoxContainer
var _dropdown_help: Label
var _open_field: StringName = &""
var _option_ids: Array[StringName] = []
var _option_entries: Array[Dictionary] = []
var _option_buttons: Array[Button] = []
var _hover_index := 0
var _message := ""
var _built := false


func _ensure_ui() -> void:
	if _built:
		return
	_built = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_NONE
	_bg = Panel.new()
	_bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_bg)
	_title = _label(Vector2(12, 8), Vector2(496, 26), 17, Palette.GOLD)
	_title.add_theme_font_override("font", DISPLAY_FONT)
	add_child(_title)
	_hint = _label(Vector2(12, 34), Vector2(496, 18), 12, Palette.TEXT_DIM)
	_hint.text = "Pick a field, then choose options. Changes stay pending until APPLY."
	add_child(_hint)
	_scroll = ScrollContainer.new()
	_scroll.position = Vector2(12, 56)
	_scroll.size = Vector2(496, 334)
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(_scroll)
	_rows_box = VBoxContainer.new()
	_rows_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_rows_box.add_theme_constant_override("separation", 6)
	_scroll.add_child(_rows_box)
	randomize_button = Button.new()
	randomize_button.position = Vector2(12, 400)
	randomize_button.size = Vector2(496, 38)
	randomize_button.text = "RANDOMIZE UNLOCKED COMPONENTS"
	randomize_button.tooltip_text = "Roll this pending build. Locked components stay exactly as selected; Apply equips the result."
	randomize_button.pressed.connect(func() -> void: randomize_requested.emit())
	add_child(randomize_button)
	_info = _label(Vector2(12, 448), Vector2(496, 108), 12, Palette.TEXT_DIM)
	_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(_info)
	_build_dropdown()


func _build_dropdown() -> void:
	_dropdown_root = Control.new()
	_dropdown_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_dropdown_root.mouse_filter = Control.MOUSE_FILTER_STOP
	_dropdown_root.visible = false
	add_child(_dropdown_root)
	_dropdown_backdrop = ColorRect.new()
	_dropdown_backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_dropdown_backdrop.color = Color(0.01, 0.01, 0.04, 0.78)
	_dropdown_backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	_dropdown_backdrop.gui_input.connect(_on_backdrop_input)
	_dropdown_root.add_child(_dropdown_backdrop)
	_dropdown_panel = Panel.new()
	_dropdown_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_dropdown_panel.offset_left = 10.0
	_dropdown_panel.offset_top = 10.0
	_dropdown_panel.offset_right = -10.0
	_dropdown_panel.offset_bottom = -10.0
	_dropdown_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_dropdown_root.add_child(_dropdown_panel)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 10)
	margin.add_theme_constant_override("margin_top", 8)
	margin.add_theme_constant_override("margin_right", 10)
	margin.add_theme_constant_override("margin_bottom", 8)
	_dropdown_panel.add_child(margin)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	margin.add_child(box)
	_dropdown_title = _label(Vector2.ZERO, Vector2(0, 22), 15, Palette.PLAYER)
	_dropdown_title.add_theme_font_override("font", DISPLAY_FONT)
	box.add_child(_dropdown_title)
	_dropdown_scroll = ScrollContainer.new()
	_dropdown_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_dropdown_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(_dropdown_scroll)
	_dropdown_list = VBoxContainer.new()
	_dropdown_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_dropdown_list.add_theme_constant_override("separation", 2)
	_dropdown_scroll.add_child(_dropdown_list)
	_dropdown_help = _label(Vector2.ZERO, Vector2(0, 54), 12, Palette.TEXT_DIM)
	_dropdown_help.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_dropdown_help.custom_minimum_size = Vector2(0, 54)
	box.add_child(_dropdown_help)


func _label(pos: Vector2, box_size: Vector2, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.position = pos
	label.size = box_size
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	return label


func setup(p_draft: WeaponLabConfig.BuildConfig, p_slot: int, p_locks: Dictionary = {}) -> void:
	_ensure_ui()
	draft = p_draft
	slot = p_slot
	locks = p_locks
	close_dropdown()
	_rebuild_rows()
	_refresh_all_labels()
	_title.text = "EDIT BUILD %s" % WeaponLabConfig.slot_label(slot)
	_message = ""
	_update_info()


func _rebuild_rows() -> void:
	for child in _rows_box.get_children():
		_rows_box.remove_child(child)
		child.queue_free()
	_row_buttons.clear()
	_lock_buttons.clear()
	_fields.clear()
	for field in BASE_FIELDS:
		_fields.append(field)
	if not WeaponLabConfig.archetype_catalog().is_empty():
		# Keep the typed archetype hook visible only when a live installer exists.
		_fields.insert(1, &"archetype")
		_fields.insert(2, &"evolution")
	for field in _fields:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		var label := Label.new()
		label.custom_minimum_size = Vector2(114, 32)
		label.text = String(FIELD_LABELS.get(field, String(field).to_upper()))
		label.add_theme_font_size_override("font_size", 12)
		label.add_theme_color_override("font_color", Palette.TEXT_DIM)
		row.add_child(label)
		var button := Button.new()
		button.custom_minimum_size = Vector2(0, 32)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.focus_mode = Control.FOCUS_ALL
		button.clip_text = true
		button.add_theme_font_size_override("font_size", 13)
		button.pressed.connect(open_dropdown.bind(field))
		button.focus_entered.connect(_on_field_focused.bind(field))
		row.add_child(button)
		var lock_button := Button.new()
		lock_button.custom_minimum_size = Vector2(72, 32)
		lock_button.add_theme_font_size_override("font_size", 11)
		lock_button.tooltip_text = "Keep %s when randomizing. Manual editing is still available." % String(FIELD_LABELS[field]).to_lower()
		lock_button.pressed.connect(toggle_lock.bind(field))
		lock_button.focus_entered.connect(_on_field_focused.bind(field))
		row.add_child(lock_button)
		_rows_box.add_child(row)
		_row_buttons[field] = button
		_lock_buttons[field] = lock_button
		_refresh_lock(field)


func focus_buttons() -> Array[Button]:
	var out: Array[Button] = []
	for field in _fields:
		out.append(button_for_field(field))
		out.append(lock_button_for_field(field))
	out.append(randomize_button)
	return out


func lock_button_for_field(field: StringName) -> Button:
	return _lock_buttons.get(field) as Button


func toggle_lock(field: StringName) -> void:
	if not _fields.has(field):
		return
	locks[field] = not bool(locks.get(field, false))
	_refresh_lock(field)
	_message = ""
	_update_info(field)


func _refresh_lock(field: StringName) -> void:
	var button := lock_button_for_field(field)
	if button == null:
		return
	var locked := bool(locks.get(field, false))
	button.text = "LOCKED" if locked else "LOCK"
	button.add_theme_color_override("font_color", Palette.GOLD if locked else Palette.TEXT_DIM)


func field_buttons() -> Array[Button]:
	var out: Array[Button] = []
	for field in _fields:
		var button := _row_buttons.get(field) as Button
		if button != null:
			out.append(button)
	return out


func button_for_field(field: StringName) -> Button:
	return _row_buttons.get(field) as Button


func dropdown_open() -> bool:
	return _dropdown_root != null and _dropdown_root.visible


func dropdown_field() -> StringName:
	return _open_field


func option_count() -> int:
	return _option_ids.size()


func option_button(index: int) -> Button:
	if index < 0 or index >= _option_buttons.size():
		return null
	return _option_buttons[index]


func current_message() -> String:
	return _message


func show_roll_message(text: String) -> void:
	_info.text = text + "\nLocks affect randomization only. Apply equips the pending build."
	_info.add_theme_color_override("font_color", Palette.GOLD)


static func _is_multi(field: StringName) -> bool:
	return MULTI_FIELDS.has(field)


func _refresh_all_labels() -> void:
	for field in _fields:
		_refresh_row(field)
	if draft != null and _info != null:
		_update_info()


func _refresh_row(field: StringName) -> void:
	var button := _row_buttons.get(field) as Button
	if button == null or draft == null:
		return
	var caps := draft.effective_caps()
	button.text = field_value_text(field, draft, caps)


static func field_value_text(field: StringName, cfg: WeaponLabConfig.BuildConfig, caps: Dictionary) -> String:
	if cfg == null:
		return "—"
	match field:
		&"primary":
			var w := WeaponLibrary.get_weapon(cfg.primary)
			if w != null:
				return "%s  (%s)" % [w.display_name, WeaponLabConfig.kind_name(int(w.kind))]
			return String(cfg.primary)
		&"missile":
			if cfg.missile == &"":
				return "None"
			var m := WeaponLibrary.get_weapon(cfg.missile)
			return m.display_name if m != null else String(cfg.missile)
		&"absorbed":
			var cap := int(caps.get("fusion_slots", 0))
			if cfg.absorbed.is_empty():
				return "None  (%d / %d)" % [0, cap]
			var names := PackedStringArray()
			for id in cfg.absorbed:
				var w := WeaponLibrary.get_weapon(id)
				names.append(w.display_name if w != null else String(id))
			return "%d / %d — %s" % [cfg.absorbed.size(), cap, ", ".join(names)]
		&"infused":
			var cap := int(caps.get("max_infused", WeaponLabConfig.MAX_INFUSED))
			if cfg.infused.is_empty():
				return "None  (%d / %d)" % [0, cap]
			var names := PackedStringArray()
			for id in cfg.infused:
				var e := FusionLibrary.essence(id)
				names.append(e.display_name if e != null else String(id))
			return "%d / %d — %s" % [cfg.infused.size(), cap, ", ".join(names)]
		&"weave":
			if cfg.weave_layers.is_empty():
				return "None"
			var names := PackedStringArray()
			for id in cfg.weave_layers:
				var layer := LayerLibrary.layer(id)
				names.append(layer.display_name if layer != null else String(id))
			return "%d — %s" % [cfg.weave_layers.size(), ", ".join(names)]
		&"upgrades":
			if cfg.upgrade_ids.is_empty():
				return "None"
			var names := PackedStringArray()
			for id in cfg.upgrade_ids:
				var def := WeaponLabConfig.registry().get_def(id)
				names.append(def.display_name if def != null else String(id))
			return "%d — %s" % [cfg.upgrade_ids.size(), ", ".join(names)]
		&"archetype":
			if cfg.archetype_id == &"":
				return "None  (legacy WeaponDef only)"
			var arch := WeaponLabConfig.archetype_entry(cfg.archetype_id)
			return String(arch.get("display_name", String(cfg.archetype_id)))
		&"evolution":
			if cfg.archetype_id == &"":
				return "—  (pick an archetype)"
			if cfg.evolution_ids.is_empty():
				return "None"
			var names := PackedStringArray()
			for id in cfg.evolution_ids:
				names.append(String(id))
			return ", ".join(names)
	return ""


func _on_field_focused(field: StringName) -> void:
	field_focused.emit(field)
	_message = ""
	_update_info(field)


func _update_info(field: StringName = &"") -> void:
	if _info == null:
		return
	var head := "Lock components to keep them when randomizing. Rolls stay pending until APPLY. Esc returns to play."
	if field != &"":
		head = "%s — %s" % [String(FIELD_LABELS.get(field, String(field))), _field_help(field)]
		if bool(locks.get(field, false)):
			head = "LOCKED FOR RANDOMIZE · " + head
	if _message != "":
		_info.text = "%s\n%s" % [_message, head]
		_info.add_theme_color_override("font_color", Palette.DANGER.lightened(0.25))
	else:
		_info.text = head
		_info.add_theme_color_override("font_color", Palette.TEXT_DIM)


func _field_help(field: StringName) -> String:
	match field:
		&"primary":
			return "Choose any live production WeaponDef. It fires as your main gun."
		&"missile":
			return "Choose a production missile WeaponDef or none. It fires beside the primary."
		&"absorbed":
			return "Guns fused into the core. Their essences ride on every hit; the cap is fusion_slots."
		&"infused":
			return "Essences infused into the core. At most %d." % WeaponLabConfig.MAX_INFUSED
		&"weave":
			return "Add individual Weave layers. Kind caps are pattern %d, behavior %d, element %d, trigger %d." % [
				LayerBalance.PATTERN_CAP, LayerBalance.BEHAVIOR_CAP,
				LayerBalance.ELEMENT_CAP, LayerBalance.TRIGGER_CAP]
		&"upgrades":
			return "Toggle production upgrade cards. Rule effects and card-validated caps apply immediately."
		&"archetype":
			return "Only live runtime-installed archetypes appear here; pending definitions are not playable."
		&"evolution":
			return "Install a real evolution card. Add its selected Weave families and transformation card first."
	return ""


func _entries_for(field: StringName) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	match field:
		&"primary", &"absorbed":
			for entry in WeaponLabConfig.weapon_catalog():
				out.append({
					"id": StringName(String(entry["id"])),
					"text": "%s  (%s)" % [String(entry["display_name"]), String(entry["kind_name"])],
					"description": String(entry["description"]),
				})
		&"missile":
			out.append({"id": &"", "text": "None", "description": "No missile secondary."})
			for entry in WeaponLabConfig.missile_catalog():
				out.append({
					"id": StringName(String(entry["id"])),
					"text": "%s  (%s)" % [String(entry["display_name"]), String(entry["kind_name"])],
					"description": String(entry["description"]),
				})
		&"infused":
			for entry in WeaponLabConfig.essence_catalog():
				out.append({
					"id": StringName(String(entry["id"])),
					"text": "%s  [%s]" % [String(entry["display_name"]), String(entry["glyph"])],
					"description": String(entry["description"]),
				})
		&"weave":
			for entry in WeaponLabConfig.layer_catalog():
				out.append({
					"id": StringName(String(entry["id"])),
					"text": "[%s] %s  [%s] cap %d" % [
						String(entry["kind_name"]), String(entry["display_name"]),
						String(entry["glyph"]), int(entry["stack_cap"])],
					"description": "%s  (kind cap %d, stack cap %d)" % [
						String(entry["description"]), int(entry["kind_cap"]), int(entry["stack_cap"])],
				})
		&"upgrades":
			for entry in WeaponLabConfig.upgrade_catalog():
				# Identity and evolution choices have dedicated, gated fields.
				if entry.archetype_id != &"":
					continue
				out.append({
					"id": StringName(String(entry["id"])),
					"text": "%s  [%s]" % [String(entry["display_name"]), String(entry["rarity_name"])],
					"description": String(entry["description"]),
				})
		&"archetype":
			out.append({"id": &"", "text": "None", "description": "Keep the legacy WeaponDef behaviour."})
			for entry in WeaponLabConfig.archetype_catalog():
				out.append({
					"id": StringName(String(entry["id"])),
					"text": String(entry["display_name"]),
					"description": String(entry["description"]),
				})
		&"evolution":
			out.append({"id": &"", "text": "None", "description": "Use the base identity."})
			if draft != null and draft.archetype_id != &"":
				var arch := WeaponLabConfig.archetype_entry(draft.archetype_id)
				var prepared := WeaponLabConfig.build_from_config(draft, slot, false)
				var rows: Array = arch.get("evolutions", [])
				for row_value: Variant in rows:
					if typeof(row_value) != TYPE_DICTIONARY:
						continue
					var row: Dictionary = row_value
					var ev_id := StringName(String(row.get("id", "")))
					var needs := ArchetypeEvolutionPolicy.missing(prepared, draft.archetype_id, ev_id)
					out.append({
						"id": ev_id,
						"text": String(row.get("display_name", String(ev_id))) + (" · Ready" if needs.is_empty() else " · Locked"),
						"description": String(row.get("description", "")) + " " + ", ".join(needs),
					})
	return out


func open_dropdown(field: StringName) -> void:
	_ensure_ui()
	if not _fields.has(field) or draft == null:
		return
	_open_field = field
	_message = ""
	_dropdown_title.text = String(FIELD_LABELS.get(field, String(field).to_upper()))
	_option_entries = _entries_for(field)
	_option_ids.clear()
	_option_buttons.clear()
	for child in _dropdown_list.get_children():
		_dropdown_list.remove_child(child)
		child.queue_free()
	for i in _option_entries.size():
		var entry: Dictionary = _option_entries[i]
		var id := StringName(String(entry["id"]))
		var button := Button.new()
		button.custom_minimum_size = Vector2(0, OPTION_H)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.focus_mode = Control.FOCUS_ALL
		button.clip_text = true
		button.add_theme_font_size_override("font_size", 13)
		button.pressed.connect(_on_option_pressed.bind(id))
		button.mouse_entered.connect(_on_option_hover.bind(id))
		_dropdown_list.add_child(button)
		_option_ids.append(id)
		_option_buttons.append(button)
	_update_option_texts()
	_hover_index = _initial_hover(field)
	_hover_index = clampi(_hover_index, 0, maxi(0, _option_ids.size() - 1))
	_dropdown_root.visible = true
	if _option_entries.is_empty():
		_dropdown_help.text = "No options are available for this field."
	else:
		_dropdown_help.text = _option_description(_hover_index)
		_focus_hover()
	dropdown_opened.emit(field)
	field_focused.emit(field)


func _initial_hover(field: StringName) -> int:
	if draft == null:
		return 0
	var current := &""
	match field:
		&"primary":
			current = draft.primary
		&"missile":
			current = draft.missile
		&"archetype":
			current = draft.archetype_id
		&"evolution":
			current = draft.evolution_ids[0] if not draft.evolution_ids.is_empty() else &""
		_:
			return 0
	return _option_ids.find(current) if _option_ids.has(current) else 0


func _update_option_texts() -> void:
	if draft == null or _option_entries.is_empty():
		return
	var selected: Array[StringName] = []
	match _open_field:
		&"primary":
			selected.append(draft.primary)
		&"missile":
			selected.append(draft.missile)
		&"absorbed":
			selected.assign(draft.absorbed)
		&"infused":
			selected.assign(draft.infused)
		&"weave":
			selected.assign(draft.weave_layers)
		&"upgrades":
			selected.assign(draft.upgrade_ids)
		&"archetype":
			selected.append(draft.archetype_id)
		&"evolution":
			selected.assign(draft.evolution_ids)
	var multi := _is_multi(_open_field)
	for i in _option_entries.size():
		var entry: Dictionary = _option_entries[i]
		var id := StringName(String(entry["id"]))
		var count := 0
		for picked in selected:
			if picked == id:
				count += 1
		var prefix := "  "
		if multi:
			prefix = "[x] " if count > 0 else "[ ] "
		else:
			prefix = "> " if count > 0 else "  "
		var suffix := "  x%d" % count if count > 1 else ""
		(_option_buttons[i] as Button).text = prefix + String(entry["text"]) + suffix


func _option_description(index: int) -> String:
	if index < 0 or index >= _option_entries.size():
		return ""
	var entry: Dictionary = _option_entries[index]
	var text := String(entry.get("description", ""))
	if draft != null and _open_field == &"absorbed":
		var cap := int(draft.effective_caps().get("fusion_slots", 0))
		text += "  (fused guns %d / %d)" % [draft.absorbed.size(), cap]
	elif draft != null and _open_field == &"infused":
		text += "  (essences %d / %d)" % [draft.infused.size(), WeaponLabConfig.MAX_INFUSED]
	return text


func _on_option_pressed(id: StringName) -> void:
	activate_option(id)


func _on_option_hover(id: StringName) -> void:
	var index := _option_ids.find(id)
	if index >= 0:
		_hover_index = index
		_dropdown_help.text = _option_description(index)


func _focus_hover() -> void:
	if _hover_index < 0 or _hover_index >= _option_buttons.size():
		return
	var button := _option_buttons[_hover_index]
	if is_inside_tree() and button.is_visible_in_tree():
		button.grab_focus()
		_dropdown_scroll.ensure_control_visible(button)


func activate_option(id: StringName) -> void:
	if not dropdown_open() or draft == null:
		return
	if _is_multi(_open_field):
		var err := _toggle_multi(_open_field, id)
		if err != "":
			_message = err
			_dropdown_help.text = err
			_update_info(_open_field)
			return
		_message = ""
		_update_option_texts()
		_refresh_row(_open_field)
		_dropdown_help.text = _option_description(_hover_index)
		_update_info(_open_field)
		changed.emit()
		return
	match _open_field:
		&"primary":
			if WeaponLibrary.get_weapon(id) == null:
				_message = "Unknown primary weapon '%s'." % String(id)
				return
			draft.primary = id
		&"missile":
			if id != &"":
				var missile := WeaponLibrary.get_weapon(id)
				if missile == null or missile.kind != WeaponDef.Kind.MISSILE:
					_message = "Secondary '%s' is not a live missile weapon." % String(id)
					return
			draft.missile = id
		&"archetype":
			if id != &"" and not WeaponLabConfig.archetype_supported(id):
				_message = "Archetype '%s' is not installed in the live runtime catalog." % String(id)
				return
			draft.archetype_id = id
			var allowed: Array[StringName] = []
			if id != &"":
				var arch := WeaponLabConfig.archetype_entry(id)
				var rows: Array = arch.get("evolutions", [])
				for row_value: Variant in rows:
					if typeof(row_value) == TYPE_DICTIONARY:
						allowed.append(StringName(String((row_value as Dictionary).get("id", ""))))
			var kept: Array[StringName] = []
			for ev in draft.evolution_ids:
				if allowed.has(ev):
					kept.append(ev)
			draft.evolution_ids.assign(kept)
		&"evolution":
			if id == &"":
				draft.evolution_ids.clear()
			else:
				var prepared := WeaponLabConfig.build_from_config(draft, slot, false)
				var needs := ArchetypeEvolutionPolicy.missing(prepared, draft.archetype_id, id)
				if not needs.is_empty():
					_message = ", ".join(needs)
					_dropdown_help.text = _message
					return
				if ArchetypeRuntimeCatalog.spec(draft.archetype_id).get("evolutions", &"") == &"single":
					draft.evolution_ids.assign([id])
				elif draft.evolution_ids.has(id):
					draft.evolution_ids.erase(id)
				else:
					draft.evolution_ids.append(id)
	var field := _open_field
	close_dropdown()
	_refresh_all_labels()
	_update_info(field)
	changed.emit()


func _toggle_multi(field: StringName, id: StringName) -> String:
	match field:
		&"absorbed":
			if draft.absorbed.has(id):
				draft.absorbed.erase(id)
				return ""
			if WeaponLibrary.get_weapon(id) == null:
				return "Unknown weapon '%s'." % String(id)
			var cap := int(draft.effective_caps().get("fusion_slots", 0))
			if draft.absorbed.size() >= cap:
				return "Fusion cap reached (%d). Remove a fused gun or add Fusion Reactor." % cap
			draft.absorbed.append(id)
			return ""
		&"infused":
			if draft.infused.has(id):
				draft.infused.erase(id)
				return ""
			if FusionLibrary.essence(id) == null:
				return "Unknown essence '%s'." % String(id)
			if draft.infused.size() >= WeaponLabConfig.MAX_INFUSED:
				return "Essence cap reached (%d). Remove an essence first." % WeaponLabConfig.MAX_INFUSED
			draft.infused.append(id)
			return ""
		&"weave":
			if draft.weave_layers.has(id):
				var index := draft.weave_layers.rfind(id)
				draft.weave_layers.remove_at(index)
				return ""
			var weave_err := WeaponLabConfig.can_add_weave_layer(draft, id)
			if weave_err != "":
				return weave_err
			draft.weave_layers.append(id)
			return ""
		&"upgrades":
			if draft.upgrade_ids.has(id):
				var at := draft.upgrade_ids.find(id)
				draft.upgrade_ids.remove_at(at)
				return ""
			var def := WeaponLabConfig.registry().get_def(id)
			if def == null:
				return "Unknown upgrade card '%s'." % String(id)
			if not WeaponLabConfig.upgrade_supported(def):
				return "Unsupported archetype card '%s'." % String(id)
			if def.archetype_id != &"":
				return "Select the archetype and evolution in their own fields."
			if def.modifier_id != &"" and not WeaponLabConfig.build_from_config(draft, slot, false).can_install(def):
				return "Modifier incompatible with this build."
			if draft.upgrade_ids.size() >= WeaponLabConfig.MAX_UPGRADES:
				return "Upgrade card cap reached (%d)." % WeaponLabConfig.MAX_UPGRADES
			draft.upgrade_ids.append(id)
			return ""
	return ""


func handle_dropdown_key(event: InputEvent) -> bool:
	if not dropdown_open():
		return false
	if _is_cancel(event):
		close_dropdown()
		return true
	if event is InputEventKey and (event as InputEventKey).echo:
		return true
	if _is_action(event, &"ui_up") or _is_key(event, KEY_UP) or _is_key(event, KEY_W) \
			or _is_pad(event, JOY_BUTTON_DPAD_UP):
		_move_hover(-1)
		return true
	if _is_action(event, &"ui_down") or _is_key(event, KEY_DOWN) or _is_key(event, KEY_S) \
			or _is_pad(event, JOY_BUTTON_DPAD_DOWN):
		_move_hover(1)
		return true
	if _is_accept(event):
		_activate_hover()
		return true
	return true


func _move_hover(direction: int) -> void:
	if _option_ids.is_empty():
		return
	_hover_index = posmod(_hover_index + direction, _option_ids.size())
	_dropdown_help.text = _option_description(_hover_index)
	_focus_hover()


func _activate_hover() -> void:
	if _hover_index < 0 or _hover_index >= _option_ids.size():
		return
	activate_option(_option_ids[_hover_index])


func close_dropdown() -> void:
	if _dropdown_root == null or not _dropdown_root.visible:
		return
	var old_field := _open_field
	_dropdown_root.visible = false
	_open_field = &""
	_option_ids.clear()
	_option_entries.clear()
	for child in _dropdown_list.get_children():
		_dropdown_list.remove_child(child)
		child.queue_free()
	_option_buttons.clear()
	var button := _row_buttons.get(old_field) as Button
	if button != null and is_inside_tree() and button.is_visible_in_tree():
		button.grab_focus()
	dropdown_closed.emit()


func _on_backdrop_input(event: InputEvent) -> void:
	var mouse := event as InputEventMouseButton
	if mouse != null and mouse.pressed and mouse.button_index == MOUSE_BUTTON_LEFT:
		close_dropdown()
		accept_event()


static func _is_action(event: InputEvent, action: StringName) -> bool:
	return event.is_action_pressed(action)


static func _is_key(event: InputEvent, key: Key) -> bool:
	var k := event as InputEventKey
	return k != null and k.pressed and (k.keycode == key or k.physical_keycode == key)


static func _is_cancel(event: InputEvent) -> bool:
	if _is_action(event, &"ui_cancel") or _is_key(event, KEY_ESCAPE):
		return true
	var j := event as InputEventJoypadButton
	return j != null and j.pressed and j.button_index == JOY_BUTTON_B


static func _is_pad(event: InputEvent, button: JoyButton) -> bool:
	var j := event as InputEventJoypadButton
	return j != null and j.pressed and j.button_index == button


static func _is_accept(event: InputEvent) -> bool:
	if _is_action(event, &"ui_accept") or _is_key(event, KEY_ENTER) or _is_key(event, KEY_KP_ENTER) \
			or _is_key(event, KEY_SPACE):
		return true
	return _is_pad(event, JOY_BUTTON_A)
