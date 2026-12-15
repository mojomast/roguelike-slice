class_name BalletStrip
extends Control
## A single priority slot above the lives panel. A cancel storm cannot hide
## a phase break, overdrive finish, or the cause of a death.

const WIDTH := 226.0
const HEIGHT := 42.0
var phrase := BalletNotes.new()
var energy := 0
var ticks := 0
var converted := 0
var message := ""
var _priority := 0
var _hold := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	offset_left = 26.0
	offset_top = -118.0
	size = Vector2(WIDTH, HEIGHT)
	EventBus.run_started.connect(func(_seed: int) -> void:
		phrase = BalletNotes.new()
		_drive(0, 0, 0)
		_hold = 0.0
		message = "")
	EventBus.overdrive_changed.connect(_drive)
	EventBus.overdrive_finished.connect(func(_at: Vector2, count: int, kind: StringName) -> void:
		ticks = 0
		announce("x%d  /  %s" % [count, String(kind).replace("_", " ").to_upper()], 4))
	EventBus.grazed.connect(func(_at: Vector2, total: int) -> void:
		phrase.graze(total)
		if phrase.milestone():
			announce("GRAZE STREAK  x%d" % phrase.streak, 2))
	EventBus.player_died.connect(func(_at: Vector2, _lives: int) -> void: phrase.advance(BalletNotes.REST))
	EventBus.death_spotlight.connect(func(_at: Vector2, _velocity: Vector2, cause: StringName) -> void:
		announce("HIT  /  " + String(cause).replace("_", " ").to_upper(), 5))
	EventBus.ballet_cancelled.connect(func(points: PackedVector2Array, value: int) -> void:
		if not points.is_empty() and value > 0:
			announce("CANCEL  +%d" % value, 1))
	EventBus.boss_phase_changed.connect(func(index: int) -> void:
		if index > 0:
			announce("BREAK  /  PHASE %d" % (index + 1), 3))
	EventBus.upgrade_chosen.connect(func(id: StringName) -> void:
		if not String(id).is_empty() and id != &"skip":
			announce("UP  /  " + String(id).replace("_", " ").to_upper(), 3))


func _drive(charge: int, remaining: int, count: int) -> void:
	energy = clampi(charge, 0, 100)
	ticks = clampi(remaining, 0, 240)
	converted = count
	queue_redraw()


func fraction() -> float:
	return ticks / 240.0 if ticks > 0 else energy / 100.0


func announce(text: String, priority: int) -> void:
	if _hold > 0.0 and _priority > priority:
		return
	message = text
	_priority = priority
	_hold = 0.6 if priority == 1 else 1.12
	queue_redraw()


func _process(delta: float) -> void:
	if phrase.streak > 0 or _hold > 0.0:
		phrase.advance(delta)
		_hold = maxf(0.0, _hold - delta)
		queue_redraw()


func _draw() -> void:
	var font := ThemeDB.fallback_font
	var tint := Palette.GOLD if ticks > 0 or energy == 100 else Palette.PLAYER
	var status := "H   OVERDRIVE    %d%%" % energy
	if ticks > 0:
		status = "OVERDRIVE   %.1fs   x%d" % [ticks / 60.0, converted]
	elif energy >= 100:
		status = "H   OVERDRIVE    READY"
	var detail := message if _hold > 0.0 else ""
	if detail == "" and phrase.streak > 0:
		detail = "GRAZE   x%d" % phrase.streak
	var top := 0.0 if detail != "" else 16.0
	draw_rect(Rect2(0, top, WIDTH, HEIGHT - top), Color(Palette.BG, 0.87))
	if detail != "":
		draw_string(font, Vector2(6, 13), detail, HORIZONTAL_ALIGNMENT_LEFT, WIDTH - 12, 12, Palette.GOLD)
	draw_string(font, Vector2(6, 30), status, HORIZONTAL_ALIGNMENT_LEFT, WIDTH - 12, 14, tint)
	for i in 10:
		var cell := Rect2(6 + i * 21.5, 34, 19.5, 4)
		draw_rect(cell, Color(tint, 0.22))
		cell.size.x *= clampf(fraction() * 10.0 - i, 0.0, 1.0)
		if cell.size.x > 0.0:
			draw_rect(cell, tint)
