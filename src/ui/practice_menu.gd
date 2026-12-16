class_name PracticeMenu
extends ColorRect

signal launched

var _rc: RunController
var _roster: Array[BossPractice] = []
var _buttons: Array[Button] = []
var _row := 0
var _boss := 0
var _phase := 0
var _speed := 2
var _unlimited := true


func _ready() -> void:
	hide()
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	color = Color(0.02, 0.03, 0.08, 0.97)


func _build_controls() -> void:
	var center := CenterContainer.new()
	add_child(center)
	center.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var box := VBoxContainer.new()
	center.add_child(box)
	var header := Label.new()
	header.text = "BOSS PRACTICE   /   UNRANKED"
	header.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	header.add_theme_color_override("font_color", Palette.GOLD)
	box.add_child(header)
	for i in 6:
		var button := Button.new()
		button.custom_minimum_size = Vector2(460, 40)
		button.focus_mode = FOCUS_NONE
		button.pressed.connect(_choose.bind(i, 1))
		box.add_child(button)
		_buttons.append(button)
	var hint := Label.new()
	hint.text = "Arrows adjust   ·   Enter select   ·   R retry in battle   ·   Esc back"
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(hint)


func open(rc: RunController) -> void:
	if rc == null:
		return
	if _buttons.is_empty():
		_build_controls()
	_rc = rc
	_roster = BossPractice.roster(rc.profile)
	_boss = 0
	_phase = 0
	_row = 5 if _roster.is_empty() else 0
	_refresh()
	show()


func _refresh() -> void:
	var empty := _roster.is_empty()
	for i in 6:
		_buttons[i].visible = not empty or i == 0 or i == 5
		_buttons[i].flat = i != _row
	_buttons[5].text = "BACK"
	_buttons[0].disabled = empty
	if empty:
		_buttons[0].text = "Encounter a boss in a run to unlock practice."
		return
	var target := _roster[_boss].target
	_buttons[0].text = "Boss   /   " + target.display_name
	_buttons[1].text = "Phase %d   /   %s" % [_phase + 1, target.phases[_phase].display_name]
	_buttons[2].text = "Bullet speed   /   %d%%" % roundi(float(BossPractice.SPEEDS[_speed]) * 100)
	_buttons[3].text = "Lives   /   " + ("Unlimited" if _unlimited else "3")
	_buttons[4].text = "START DRILL"


func _choose(index: int, direction: int) -> void:
	_row = index
	match index:
		0:
			_boss = posmod(_boss + direction, _roster.size())
			_phase = 0
		1:
			_phase = posmod(_phase + direction, _roster[_boss].target.phases.size())
		2:
			_speed = posmod(_speed + direction, BossPractice.SPEEDS.size())
		3:
			_unlimited = not _unlimited
		4:
			if _rc.start_practice(_roster[_boss].target.id, _phase, BossPractice.SPEEDS[_speed], _unlimited):
				launched.emit()
		5:
			hide()
	_refresh()


func handle(event: InputEvent) -> void:
	if not event.is_pressed() or event.is_echo():
		return
	if event.is_action_pressed("pause") or event.is_action_pressed("ui_cancel"):
		hide()
	elif event.is_action_pressed("confirm") or event.is_action_pressed("ui_accept"):
		_choose(_row, 1)
	elif not _roster.is_empty():
		if event.is_action_pressed("ui_up") or event.is_action_pressed("ui_down"):
			_row = posmod(_row + (-1 if event.is_action_pressed("ui_up") else 1), 6)
			_refresh()
		elif _row < 4 and (event.is_action_pressed("ui_left") or event.is_action_pressed("ui_right")):
			_choose(_row, -1 if event.is_action_pressed("ui_left") else 1)
