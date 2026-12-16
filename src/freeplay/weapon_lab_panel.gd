class_name WeaponLabPanel
extends Control
## Full-screen Weapon Lab editor. Two editable drafts A/B, a separate active
## swap control, scenario/safe-mode controls, Reset and Apply/Close/Exit.
## Talks to its owner through signals; it never touches gameplay systems.

signal apply_requested(slot: int, build: WeaponLabConfig.BuildConfig)
signal edit_slot_changed(slot: int)
signal swap_requested
signal reset_requested
signal scenario_changed(scenario_id: StringName)
signal safe_mode_changed(enabled: bool)
signal close_requested
signal exit_requested
signal spawn_requested(enemy_id: StringName, count: int, stationary: bool)
signal clear_enemies_requested
signal damage_numbers_changed(enabled: bool)

const DISPLAY_FONT := preload("res://assets/fonts/Bungee-Regular.ttf")
const VIEW := Vector2(1280, 720)
const HEADER_RECT := Rect2(16, 10, 1248, 54)
const EDITOR_RECT := Rect2(16, 72, 520, 568)
const DETAIL_RECT := Rect2(548, 72, 716, 568)
const FOOTER_RECT := Rect2(16, 648, 1248, 60)

var editor: WeaponLabBuildEditor
var range_controls: WeaponLabRangeControls

var _catalog: WeaponLabConfig
var _drafts: Array[WeaponLabConfig.BuildConfig] = []
var _locks: Array[Dictionary] = [{}, {}]
var _randoms: Array[SeededRng] = []
var _edit_slot := 0
var _active_slot := 0
var _scenario: StringName = WeaponLabTargets.SCENARIO_DURABLE
var _safe_mode := true
var _status_override := ""
var _built := false
var _buttons: Dictionary = {}
var _focusables: Array[Button] = []
var _bg: ColorRect
var _title_label: Label
var _subtitle_label: Label
var _active_label: Label
var _detail_panel: Panel
var _detail_title: Label
var _detail_primary: Label
var _detail_missile: Label
var _detail_fusion: Label
var _detail_weave: Label
var _detail_upgrades: Label
var _detail_caps: Label
var _status_label: Label


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_NONE
	_ensure_ui()
	visible = false


func _ensure_ui() -> void:
	if _built:
		return
	_built = true
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_NONE
	_bg = ColorRect.new()
	_bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_bg.color = Color(0.015, 0.018, 0.045, 0.97)
	_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_bg)
	_title_label = _label(Vector2(28, 14), Vector2(560, 26), 22, Palette.GOLD)
	_title_label.add_theme_font_override("font", DISPLAY_FONT)
	_title_label.text = "WEAPON LAB  /  FREEPLAY"
	add_child(_title_label)
	_subtitle_label = _label(Vector2(28, 38), Vector2(640, 18), 12, Palette.TEXT_DIM)
	_subtitle_label.text = "Edit A/B here, Apply to equip, then Tab swaps the active gun in play."
	add_child(_subtitle_label)
	var edit_a := _button("edit_a", "EDIT A [1]", Vector2(668, 18), Vector2(150, 38))
	edit_a.pressed.connect(_on_edit_button.bind(WeaponLabConfig.SLOT_A))
	var edit_b := _button("edit_b", "EDIT B [2]", Vector2(828, 18), Vector2(150, 38))
	edit_b.pressed.connect(_on_edit_button.bind(WeaponLabConfig.SLOT_B))
	_active_label = _label(Vector2(992, 18), Vector2(256, 38), 13, Palette.PLAYER)
	_active_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_active_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	add_child(_active_label)
	editor = WeaponLabBuildEditor.new()
	editor.position = EDITOR_RECT.position
	editor.size = EDITOR_RECT.size
	add_child(editor)
	editor.changed.connect(_on_editor_changed)
	editor.randomize_requested.connect(randomize_draft)
	_build_detail()
	_build_footer()


func _build_detail() -> void:
	_detail_panel = Panel.new()
	_detail_panel.position = DETAIL_RECT.position
	_detail_panel.size = DETAIL_RECT.size
	_detail_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_detail_panel)
	_detail_panel.gui_input.connect(_on_detail_gui)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 14)
	margin.add_theme_constant_override("margin_top", 12)
	margin.add_theme_constant_override("margin_right", 14)
	margin.add_theme_constant_override("margin_bottom", 12)
	_detail_panel.add_child(margin)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	margin.add_child(column)
	range_controls = WeaponLabRangeControls.new()
	column.add_child(range_controls)
	range_controls.spawn_requested.connect(_request_spawn)
	range_controls.clear_requested.connect(_request_clear_enemies)
	range_controls.damage_numbers_changed.connect(_request_damage_numbers)
	column.add_child(HSeparator.new())
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(scroll)
	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", 7)
	scroll.add_child(box)
	_detail_title = _detail_label(box, 19, Palette.PLAYER, true)
	_detail_primary = _detail_label(box, 14, Palette.TEXT)
	_detail_missile = _detail_label(box, 14, Palette.TEXT)
	_detail_fusion = _detail_label(box, 13, Palette.TEXT)
	_detail_weave = _detail_label(box, 13, Palette.TEXT)
	_detail_upgrades = _detail_label(box, 13, Palette.TEXT)
	_detail_caps = _detail_label(box, 13, Palette.TEXT_DIM)
	_status_label = _detail_label(box, 14, Palette.GOLD)


func _detail_label(parent: Node, font_size: int, color: Color, display := false) -> Label:
	var label := Label.new()
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	if display:
		label.add_theme_font_override("font", DISPLAY_FONT)
	parent.add_child(label)
	return label


func _build_footer() -> void:
	var row := HBoxContainer.new()
	row.position = FOOTER_RECT.position
	row.size = FOOTER_RECT.size
	row.add_theme_constant_override("separation", 8)
	add_child(row)
	_add_footer_button(row, "apply", "APPLY", apply, 110)
	_add_footer_button(row, "reset", "RESET ARENA", request_reset, 132)
	_add_footer_button(row, "swap", "SWAP ACTIVE", request_swap, 140)
	_add_footer_button(row, "scenario", "SCENARIO", cycle_scenario, 250)
	_add_footer_button(row, "safe", "SAFE MODE: ON", toggle_safe_mode, 150)
	_add_footer_button(row, "close", "CLOSE (ESC)", request_close, 130)
	_add_footer_button(row, "exit", "EXIT LAB", request_exit, 110)


func _add_footer_button(parent: Node, key: String, text: String, callback: Callable, min_width: float) -> Button:
	var button := Button.new()
	button.custom_minimum_size = Vector2(min_width, 48)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.text = text
	button.focus_mode = Control.FOCUS_ALL
	button.add_theme_font_size_override("font_size", 13)
	button.pressed.connect(callback)
	parent.add_child(button)
	_buttons[key] = button
	return button


func _button(key: String, text: String, pos: Vector2, box_size: Vector2) -> Button:
	var button := Button.new()
	button.position = pos
	button.size = box_size
	button.text = text
	button.focus_mode = Control.FOCUS_ALL
	button.add_theme_font_size_override("font_size", 13)
	add_child(button)
	_buttons[key] = button
	return button


func _label(pos: Vector2, box_size: Vector2, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.position = pos
	label.size = box_size
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	return label


# --- Public UI API ---------------------------------------------------------

static func section_rects() -> Dictionary:
	return {
		"header": HEADER_RECT,
		"editor": EDITOR_RECT,
		"detail": DETAIL_RECT,
		"footer": FOOTER_RECT,
	}


static func layout_fits(view: Vector2 = VIEW) -> bool:
	var rects := section_rects()
	var bounds := Rect2(Vector2.ZERO, view)
	for key: String in rects:
		var rect: Rect2 = rects[key]
		if not bounds.encloses(rect.grow(-0.01)):
			return false
	var keys: Array[String] = ["header", "editor", "detail", "footer"]
	for i in keys.size():
		for j in range(i + 1, keys.size()):
			var a: Rect2 = rects[keys[i]]
			var b: Rect2 = rects[keys[j]]
			if a.intersects(b):
				return false
	return true


static func dropdown_size() -> Vector2:
	return EDITOR_RECT.size - Vector2(20, 20)


func open(catalog: WeaponLabConfig, active_slot: int, scenario_id: StringName, p_safe_mode: bool) -> void:
	_ensure_ui()
	configure(catalog, active_slot, scenario_id, p_safe_mode)
	visible = true
	_refresh_focusables()
	_move_focus_to(0)


func configure(catalog: WeaponLabConfig, active_slot: int, scenario_id: StringName, p_safe_mode: bool) -> void:
	_ensure_ui()
	_catalog = catalog if catalog != null else WeaponLabConfig.new()
	_drafts.clear()
	for i in WeaponLabConfig.SLOT_COUNT:
		var source: WeaponLabConfig.BuildConfig = _catalog.builds[i] if i < _catalog.builds.size() else null
		_drafts.append(source.duplicate_config() if source != null else WeaponLabConfig.default_build(i))
	_active_slot = clampi(active_slot, 0, WeaponLabConfig.SLOT_COUNT - 1)
	_edit_slot = _active_slot
	_scenario = scenario_id if WeaponLabTargets.SCENARIOS.has(scenario_id) else WeaponLabTargets.SCENARIO_DURABLE
	_safe_mode = p_safe_mode
	_status_override = ""
	if _randoms.is_empty():
		set_random_seed(4040404)
	editor.setup(_drafts[_edit_slot], _edit_slot, _locks[_edit_slot])
	_buttons["randomize"] = editor.randomize_button
	_refresh_focusables()
	_refresh_buttons()
	_refresh_details()


func close() -> void:
	if editor != null:
		editor.close_dropdown()
	if range_controls != null:
		range_controls.close_dropdown()
	visible = false


func is_open() -> bool:
	return visible


func button(action: String) -> Button:
	return _buttons.get(action) as Button


func current_slot() -> int:
	return _edit_slot


func current_draft() -> WeaponLabConfig.BuildConfig:
	if _edit_slot < 0 or _edit_slot >= _drafts.size():
		return null
	return _drafts[_edit_slot]


func scenario_id() -> StringName:
	return _scenario


func safe_mode() -> bool:
	return _safe_mode


func dropdown_open() -> bool:
	return editor != null and editor.dropdown_open()


func open_field(field: StringName) -> void:
	if editor != null:
		editor.open_dropdown(field)
		_refresh_focusables()


func apply() -> void:
	if _guard_dropdown():
		return
	var draft := current_draft()
	if draft == null:
		return
	var errors := WeaponLabConfig.validate_build(draft)
	if not errors.is_empty():
		_status_override = "FIX BEFORE APPLY:\n" + WeaponLabConfig.join_errors(errors)
		_refresh_details()
		return
	_status_override = ""
	_refresh_details()
	var copy := draft.duplicate_config()
	apply_requested.emit(_edit_slot, copy)


func set_random_seed(run_seed: int) -> void:
	_randoms.clear()
	for slot in WeaponLabConfig.SLOT_COUNT:
		_randoms.append(SeededRng.new(SeededRng.derive(run_seed, "weapon-lab-roll:%d" % slot)))


func randomize_draft() -> void:
	if _guard_dropdown():
		return
	var current := current_draft()
	if current == null:
		return
	var rolled := WeaponLabRandomizer.roll(current, _locks[_edit_slot], _randoms[_edit_slot])
	if not WeaponLabConfig.validate_build(rolled).is_empty():
		show_status("Fix the current build or unlock conflicting components before randomizing.")
		editor.show_roll_message(_status_override)
		return
	var changed := rolled.to_dict() != current.to_dict()
	current.copy_from(rolled)
	editor.setup(current, _edit_slot, _locks[_edit_slot])
	_refresh_focusables()
	editor.randomize_button.grab_focus()
	show_status("Randomized build %s. Locks kept; press APPLY to equip." % WeaponLabConfig.slot_label(_edit_slot)
		if changed else "No change: unlock more components to allow another valid combination.")
	editor.show_roll_message(_status_override)


func _request_spawn(id: StringName, count: int, stationary: bool) -> void:
	if not _guard_dropdown():
		spawn_requested.emit(id, count, stationary)


func _request_clear_enemies() -> void:
	if not _guard_dropdown():
		clear_enemies_requested.emit()


func _request_damage_numbers(enabled: bool) -> void:
	if _guard_dropdown():
		range_controls.set_damage_enabled(not enabled)
		return
	damage_numbers_changed.emit(enabled)


func request_reset() -> void:
	if _guard_dropdown():
		return
	reset_requested.emit()


func request_swap() -> void:
	if _guard_dropdown():
		return
	swap_requested.emit()


func cycle_scenario() -> void:
	if _guard_dropdown():
		return
	var index := WeaponLabTargets.SCENARIOS.find(_scenario)
	var next := WeaponLabTargets.SCENARIOS[posmod(index + 1, WeaponLabTargets.SCENARIOS.size())]
	_scenario = next
	_status_override = ""
	_refresh_buttons()
	_refresh_details()
	scenario_changed.emit(_scenario)


func set_scenario(id: StringName) -> void:
	if not WeaponLabTargets.SCENARIOS.has(id):
		return
	_scenario = id
	_refresh_buttons()


func toggle_safe_mode() -> void:
	if _guard_dropdown():
		return
	_safe_mode = not _safe_mode
	_refresh_buttons()
	safe_mode_changed.emit(_safe_mode)


func set_live_state(active_slot: int, scenario_id: StringName, p_safe_mode: bool) -> void:
	_active_slot = clampi(active_slot, 0, WeaponLabConfig.SLOT_COUNT - 1)
	if WeaponLabTargets.SCENARIOS.has(scenario_id):
		_scenario = scenario_id
	_safe_mode = p_safe_mode
	_refresh_buttons()
	_refresh_details()


func request_close() -> void:
	if _guard_dropdown():
		return
	close()
	close_requested.emit()


func request_exit() -> void:
	if _guard_dropdown():
		return
	exit_requested.emit()


func select_edit_slot(slot: int) -> void:
	if slot < 0 or slot >= WeaponLabConfig.SLOT_COUNT:
		return
	if editor != null:
		editor.close_dropdown()
	_edit_slot = slot
	_status_override = ""
	editor.setup(_drafts[_edit_slot], _edit_slot, _locks[_edit_slot])
	_refresh_focusables()
	_refresh_buttons()
	_refresh_details()
	edit_slot_changed.emit(_edit_slot)


func show_status(text: String) -> void:
	_status_override = text
	_refresh_details()


func set_status_inline(text: String) -> void:
	_status_override = text


func status_text() -> String:
	return _status_label.text if _status_label != null else ""


# --- State rendering -------------------------------------------------------

func _on_edit_button(slot: int) -> void:
	if _guard_dropdown():
		return
	select_edit_slot(slot)


func _on_detail_gui(event: InputEvent) -> void:
	if _guard_dropdown():
		accept_event()
	elif event is InputEventMouseButton and (event as InputEventMouseButton).pressed:
		accept_event()


func _guard_dropdown() -> bool:
	if dropdown_open():
		editor.close_dropdown()
		return true
	if range_controls != null and range_controls.dropdown_open():
		range_controls.close_dropdown()
		return true
	return false


func _on_editor_changed() -> void:
	_status_override = ""
	_refresh_details()


func _refresh_buttons() -> void:
	if not _built:
		return
	var edit_a := button("edit_a")
	var edit_b := button("edit_b")
	if edit_a != null:
		edit_a.text = "EDIT A [1]" + (" *" if _edit_slot == 0 else "")
	if edit_b != null:
		edit_b.text = "EDIT B [2]" + (" *" if _edit_slot == 1 else "")
	_active_label.text = "ACTIVE: %s   ·   EDITING: %s" % [
		WeaponLabConfig.slot_label(_active_slot), WeaponLabConfig.slot_label(_edit_slot)]
	var scenario_button := button("scenario")
	if scenario_button != null:
		scenario_button.text = "SCENARIO: " + _scenario_label(_scenario).to_upper()
	var safe_button := button("safe")
	if safe_button != null:
		safe_button.text = "SAFE MODE: " + ("ON" if _safe_mode else "OFF")


static func _scenario_label(id: StringName) -> String:
	match id:
		WeaponLabTargets.SCENARIO_EMPTY:
			return "Empty range"
		WeaponLabTargets.SCENARIO_GROUP:
			return "Respawn group"
		WeaponLabTargets.SCENARIO_REFLECT:
			return "Reflect shots"
		_:
			return "Durable target"


func _refresh_details() -> void:
	if not _built or _detail_title == null:
		return
	var draft := current_draft()
	if draft == null:
		return
	var role := "ACTIVE" if _edit_slot == _active_slot else "PARKED"
	_detail_title.text = "BUILD %s — %s" % [WeaponLabConfig.slot_label(_edit_slot), role]
	var primary := WeaponLibrary.get_weapon(draft.primary)
	if primary != null:
		_detail_primary.text = "PRIMARY  %s — %s" % [primary.display_name, WeaponLabConfig.weapon_description(primary)]
	else:
		_detail_primary.text = "PRIMARY  invalid (%s)" % String(draft.primary)
	if draft.missile == &"":
		_detail_missile.text = "MISSILE  None"
	else:
		var missile := WeaponLibrary.get_weapon(draft.missile)
		if missile != null:
			_detail_missile.text = "MISSILE  %s — %s" % [missile.display_name, WeaponLabConfig.weapon_description(missile)]
		else:
			_detail_missile.text = "MISSILE  invalid (%s)" % String(draft.missile)
	_detail_fusion.text = _fusion_text(draft)
	_detail_weave.text = _weave_text(draft)
	_detail_upgrades.text = _upgrades_text(draft)
	_detail_caps.text = _caps_text(draft)
	var errors := WeaponLabConfig.validate_build(draft)
	if _status_override != "":
		_status_label.text = _status_override
		_status_label.add_theme_color_override("font_color", Palette.GOLD)
	elif not errors.is_empty():
		_status_label.text = "FIX BEFORE APPLY: " + WeaponLabConfig.join_errors(errors, " · ")
		_status_label.add_theme_color_override("font_color", Palette.DANGER.lightened(0.25))
	else:
		_status_label.text = "Ready to Apply. Fusion and Weave are kept per slot across swaps."
		_status_label.add_theme_color_override("font_color", Palette.PLAYER)


func _fusion_text(cfg: WeaponLabConfig.BuildConfig) -> String:
	var caps := cfg.effective_caps()
	var cap := int(caps.get("fusion_slots", 0))
	var names := PackedStringArray()
	for id in cfg.absorbed:
		var w := WeaponLibrary.get_weapon(id)
		names.append(w.display_name if w != null else String(id))
	var essence_names := PackedStringArray()
	for id in cfg.infused:
		var e := FusionLibrary.essence(id)
		essence_names.append(e.display_name if e != null else String(id))
	var essence_ids: Array[StringName] = []
	_append_essence(essence_ids, cfg.primary)
	for id in cfg.absorbed:
		_append_essence(essence_ids, id)
	for id in cfg.infused:
		essence_ids.append(id)
	_append_essence(essence_ids, cfg.missile)
	var recipe := FusionLibrary.resolve(essence_ids)
	var recipe_name := "none"
	if recipe != null:
		recipe_name = recipe.display_name if recipe.display_name != "" else String(recipe.id)
	var fused := "none" if names.is_empty() else ", ".join(names)
	var infused := "none" if essence_names.is_empty() else ", ".join(essence_names)
	return "FUSION  fused %d/%d [%s] · infused %d/%d [%s] · recipe: %s · potency x%.2f" % [
		cfg.absorbed.size(), cap, fused,
		cfg.infused.size(), WeaponLabConfig.MAX_INFUSED, infused,
		recipe_name, float(caps.get("fusion_potency", 1.0))]


static func _append_essence(out: Array[StringName], weapon_id: StringName) -> void:
	var essence := FusionCore.essence_of(weapon_id)
	if essence != &"":
		out.append(essence)


func _weave_text(cfg: WeaponLabConfig.BuildConfig) -> String:
	var stack := WeaponLabConfig.weave_preview(cfg)
	var caps := cfg.effective_caps()
	var lines := PackedStringArray()
	lines.append("WEAVE  [%s]" % stack.compact())
	var layers := PackedStringArray()
	for id in stack.order:
		var def := LayerLibrary.layer(id)
		var title := def.display_name if def != null else String(id)
		layers.append("%s x%d" % [title, stack.stacks_of(id)])
	if layers.is_empty():
		layers.append("none")
	lines.append("layers: " + ", ".join(layers))
	var extra := stack.tutorial_lines()
	if not extra.is_empty():
		lines.append(" · ".join(extra))
	lines.append("caps: pattern %d · behavior %d · element %d · trigger %d" % [
		int(caps.get("pattern_cap", LayerBalance.PATTERN_CAP)),
		int(caps.get("behavior_cap", LayerBalance.BEHAVIOR_CAP)),
		int(caps.get("element_cap", LayerBalance.ELEMENT_CAP)),
		int(caps.get("trigger_cap", LayerBalance.TRIGGER_CAP))])
	return "\n".join(lines)


func _upgrades_text(cfg: WeaponLabConfig.BuildConfig) -> String:
	if cfg.upgrade_ids.is_empty():
		return "UPGRADE CARDS  None"
	var lines := PackedStringArray()
	lines.append("UPGRADE CARDS  %d / %d" % [cfg.upgrade_ids.size(), WeaponLabConfig.MAX_UPGRADES])
	for id in cfg.upgrade_ids:
		var def := WeaponLabConfig.registry().get_def(id)
		if def != null:
			lines.append("· %s — %s" % [def.display_name, def.description])
		else:
			lines.append("· unknown (%s)" % String(id))
	return "\n".join(lines)


func _caps_text(cfg: WeaponLabConfig.BuildConfig) -> String:
	var c := cfg.effective_caps()
	return "EFFECTIVE CAPS  damage x%.2f · fire rate x%.2f · width x%.2f · missiles %d · options %d · fusion slots %d · essences %d · potency x%.2f · recursion %d" % [
		float(c.get("damage_mult", 1.0)), float(c.get("fire_rate_mult", 1.0)),
		float(c.get("laser_width_mult", 1.0)), int(c.get("missile_count", 1)),
		int(c.get("max_options", 0)), int(c.get("fusion_slots", 0)),
		int(c.get("max_infused", WeaponLabConfig.MAX_INFUSED)),
		float(c.get("fusion_potency", 1.0)), int(c.get("fusion_recursion", 0))]


# --- Input and focus -------------------------------------------------------

func _refresh_focusables() -> void:
	_focusables.clear()
	for key in ["edit_a", "edit_b"]:
		var header_button := button(key)
		if header_button != null:
			_focusables.append(header_button)
	if editor != null:
		for field_button in editor.focus_buttons():
			_focusables.append(field_button)
	if range_controls != null:
		_focusables.append_array(range_controls.focus_buttons())
	for key in ["apply", "reset", "swap", "scenario", "safe", "close", "exit"]:
		var footer_button := button(key)
		if footer_button != null:
			_focusables.append(footer_button)


func _move_focus_to(index: int) -> void:
	if _focusables.is_empty():
		return
	var button_at := _focusables[posmod(index, _focusables.size())]
	if is_inside_tree() and button_at.is_visible_in_tree():
		button_at.grab_focus()


func _move_focus(direction: int) -> void:
	if _focusables.is_empty():
		_refresh_focusables()
	if _focusables.is_empty():
		return
	var owner_control: Control = null
	if is_inside_tree():
		owner_control = get_viewport().gui_get_focus_owner()
	var index := _focusables.find(owner_control)
	if index < 0:
		index = 0 if direction > 0 else _focusables.size() - 1
	else:
		index = posmod(index + direction, _focusables.size())
	_move_focus_to(index)


func _activate_focused() -> void:
	var focused: Button = null
	if is_inside_tree():
		focused = get_viewport().gui_get_focus_owner() as Button
	if focused != null and _focusables.has(focused):
		if focused is OptionButton:
			(focused as OptionButton).show_popup()
		else:
			focused.pressed.emit()
	else:
		_move_focus_to(0)


func _input(event: InputEvent) -> void:
	if not visible:
		return
	# The enemy popup owns its keyboard/pad navigation and cancellation.
	if range_controls != null and range_controls.dropdown_open():
		return
	if event is InputEventJoypadMotion:
		_consume_input()
		return
	if not (event is InputEventKey or event is InputEventJoypadButton or event is InputEventAction):
		return
	if dropdown_open():
		editor.handle_dropdown_key(event)
		_consume_input()
		return
	if _is_cancel(event):
		request_close()
		_consume_input()
		return
	if _is_key(event, KEY_1) or _is_key(event, KEY_KP_1):
		select_edit_slot(WeaponLabConfig.SLOT_A)
		_consume_input()
		return
	if _is_key(event, KEY_2) or _is_key(event, KEY_KP_2):
		select_edit_slot(WeaponLabConfig.SLOT_B)
		_consume_input()
		return
	if _is_pad(event, JOY_BUTTON_Y):
		select_edit_slot(1 - _edit_slot)
		_consume_input()
		return
	var echo_key := event is InputEventKey and (event as InputEventKey).echo
	if not echo_key:
		if _is_action(event, &"ui_focus_prev") or _is_key(event, KEY_TAB) and _is_shift(event):
			_move_focus(-1)
			_consume_input()
			return
		if _is_action(event, &"ui_focus_next") or _is_key(event, KEY_TAB):
			_move_focus(1)
			_consume_input()
			return
		if _is_action(event, &"ui_up") or _is_key(event, KEY_UP) or _is_key(event, KEY_W) \
				or _is_pad(event, JOY_BUTTON_DPAD_UP):
			_move_focus(-1)
			_consume_input()
			return
		if _is_action(event, &"ui_down") or _is_key(event, KEY_DOWN) or _is_key(event, KEY_S) \
				or _is_pad(event, JOY_BUTTON_DPAD_DOWN):
			_move_focus(1)
			_consume_input()
			return
		if _is_action(event, &"ui_left") or _is_key(event, KEY_LEFT) or _is_key(event, KEY_A) \
				or _is_pad(event, JOY_BUTTON_DPAD_LEFT):
			_move_focus(-1)
			_consume_input()
			return
		if _is_action(event, &"ui_right") or _is_key(event, KEY_RIGHT) or _is_key(event, KEY_D) \
				or _is_pad(event, JOY_BUTTON_DPAD_RIGHT):
			_move_focus(1)
			_consume_input()
			return
		if _is_accept(event):
			_activate_focused()
			_consume_input()
			return
	_consume_input()


func _gui_input(event: InputEvent) -> void:
	var mouse := event as InputEventMouseButton
	if mouse == null or not mouse.pressed:
		return
	if _guard_dropdown():
		accept_event()
		return
	accept_event()


func _consume_input() -> void:
	var vp := get_viewport()
	if vp != null:
		vp.set_input_as_handled()


static func _is_action(event: InputEvent, action: StringName) -> bool:
	return event.is_action_pressed(action)


static func _is_key(event: InputEvent, key: Key) -> bool:
	var k := event as InputEventKey
	return k != null and k.pressed and (k.keycode == key or k.physical_keycode == key)


static func _is_shift(event: InputEvent) -> bool:
	var k := event as InputEventKey
	return k != null and k.shift_pressed


static func _is_pad(event: InputEvent, button: JoyButton) -> bool:
	var j := event as InputEventJoypadButton
	return j != null and j.pressed and j.button_index == button


static func _is_cancel(event: InputEvent) -> bool:
	if _is_action(event, &"ui_cancel") or _is_key(event, KEY_ESCAPE):
		return true
	return _is_pad(event, JOY_BUTTON_B)


static func _is_accept(event: InputEvent) -> bool:
	if _is_action(event, &"ui_accept") or _is_key(event, KEY_ENTER) or _is_key(event, KEY_KP_ENTER) \
			or _is_key(event, KEY_SPACE):
		return true
	return _is_pad(event, JOY_BUTTON_A)
