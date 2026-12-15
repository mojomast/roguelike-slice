class_name RunArcadePanel
extends Control
## Continue countdown, bonus-stage cash-out and the sector's side objectives.
## RunController owns the rules; this control only draws them and reports keys.

signal accepted
signal declined
signal cashed_out

const DISPLAY_FONT := preload("res://assets/fonts/Bungee-Regular.ttf")

var prompt_open := false

var _mode := ""
var _objective_text := ""
## A shop or boon prompt (not this panel's own continue/bonus) is covering the
## playfield. The objective block sits on the card titles, so it hides.
var _external_prompt := false
var _emitting_prompt := false
var _objectives: Label
var _dim: ColorRect
var _title: Label
var _body: Label


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_objectives = Label.new()
	_objectives.position = Vector2(24, 136)
	_objectives.add_theme_font_override("font", DISPLAY_FONT)
	_objectives.add_theme_font_size_override("font_size", 14)
	_objectives.add_theme_color_override("font_color", Palette.TEXT)
	_objectives.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_objectives.visible = false
	add_child(_objectives)
	# Leave modal prompts and the objectives' own visibility rules intact.
	EventBus.typing_segment_started.connect(func(_id: StringName) -> void: _objectives.modulate.a = 0)
	EventBus.typing_segment_ended.connect(func(_id: StringName, _stats: Dictionary) -> void: _objectives.modulate.a = 1)
	EventBus.run_started.connect(func(_seed: int) -> void: _objectives.modulate.a = 1)
	_dim = ColorRect.new()
	_dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_dim.color = Color(0.02, 0.03, 0.07, 0.82)
	_dim.visible = false
	_dim.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_dim)
	var column := VBoxContainer.new()
	column.set_anchors_preset(Control.PRESET_FULL_RECT)
	column.offset_left = 120
	column.offset_right = -120
	column.offset_top = 180
	column.offset_bottom = -120
	column.add_theme_constant_override("separation", 16)
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dim.add_child(column)
	_title = _label(32, Palette.GOLD)
	_body = _label(18, Palette.TEXT)
	_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(_title)
	column.add_child(_body)
	if not EventBus.prompt_open_changed.is_connected(_on_prompt_open_changed):
		EventBus.prompt_open_changed.connect(_on_prompt_open_changed)


func _exit_tree() -> void:
	if EventBus.prompt_open_changed.is_connected(_on_prompt_open_changed):
		EventBus.prompt_open_changed.disconnect(_on_prompt_open_changed)


## Side objectives stay up during a sector and hide while any prompt (this
## panel's continue/bonus, or the shop/boon prompt) is open.
static func objectives_visible(has_text: bool, own_prompt: bool, external_prompt: bool) -> bool:
	return has_text and not own_prompt and not external_prompt


func show_objectives(arcade: RunArcade) -> void:
	if _mode != "":
		return
	_apply_objectives(arcade)


func show_continue(arcade: RunArcade) -> void:
	_mode = "continue"
	prompt_open = true
	_dim.visible = true
	_title.text = "CONTINUE?"
	_body.text = _continue_text(arcade)
	_sync_objectives()
	_emit_prompt(true)


func show_bonus(arcade: RunArcade) -> void:
	_mode = "bonus"
	prompt_open = true
	_dim.visible = true
	_dim.color = Color(0.02, 0.03, 0.07, 0.35)
	_title.text = "BONUS STAGE"
	_body.text = _bonus_text(arcade)
	_sync_objectives()
	_emit_prompt(true)


func refresh(arcade: RunArcade) -> void:
	if arcade == null:
		return
	if _mode == "continue":
		_body.text = _continue_text(arcade)
	elif _mode == "bonus":
		_body.text = _bonus_text(arcade)
	elif _mode == "":
		_apply_objectives(arcade)


func hide_prompt() -> void:
	var was_open := prompt_open
	prompt_open = false
	_mode = ""
	if _dim != null:
		_dim.visible = false
		_dim.color = Color(0.02, 0.03, 0.07, 0.82)
	_sync_objectives()
	if was_open:
		_emit_prompt(false)


func hide_all() -> void:
	hide_prompt()
	_objective_text = ""
	if _objectives != null:
		_objectives.text = ""
	_sync_objectives()


func _on_prompt_open_changed(open: bool) -> void:
	if _emitting_prompt:
		return
	_external_prompt = open
	_sync_objectives()


func _emit_prompt(open: bool) -> void:
	_emitting_prompt = true
	EventBus.prompt_open_changed.emit(open)
	_emitting_prompt = false


func _sync_objectives() -> void:
	if _objectives == null:
		return
	_objectives.visible = objectives_visible(_objective_text != "", prompt_open or _mode != "", _external_prompt)


func _apply_objectives(arcade: RunArcade) -> void:
	if _objectives == null or arcade == null:
		return
	var lines := arcade.objective_lines()
	lines.append(arcade.extend_hint())
	_objective_text = "\n".join(lines)
	_objectives.text = _objective_text
	_sync_objectives()


func _continue_text(arcade: RunArcade) -> String:
	var left := arcade.continues.continues_used()
	var remain := arcade.continues.continue_limit - left
	return "Lives return to %d. Score resets. This run leaves the leaderboard.\n%d seconds. Enter continues. Esc ends the run.\nContinues left after this one: %d." % [
		ContinueRules.CONTINUE_LIVES, arcade.seconds_left(), maxi(0, remain - 1)]


func _bonus_text(arcade: RunArcade) -> String:
	return "Medal rush. %d seconds. Collect every medal for a perfect bonus.\nEnter cashes out. Picked up %d / %d." % [
		arcade.bonus_seconds_left(), arcade.rush_collected, RunArcade.BONUS_MEDALS]


func _unhandled_input(event: InputEvent) -> void:
	if _mode == "" or not (event is InputEventKey):
		return
	var key := event as InputEventKey
	if not key.pressed or key.echo:
		return
	if key.is_action_pressed("confirm"):
		if _mode == "continue":
			accepted.emit()
		else:
			cashed_out.emit()
		get_viewport().set_input_as_handled()
	elif key.is_action_pressed("pause") and _mode == "continue":
		declined.emit()
		get_viewport().set_input_as_handled()


func _label(size: int, color: Color) -> Label:
	var label := Label.new()
	label.add_theme_font_override("font", DISPLAY_FONT)
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label
