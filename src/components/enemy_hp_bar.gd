class_name EnemyHpBar
extends Node2D
## Thin health bar above a sized enemy. Drawn on demand: it redraws when the
## health changes, and in DAMAGED mode fades out a moment after the last hit.
## Presentation only; reads Health, never changes it.

const SHOW_TIME := 2.2
const HEIGHT := 5.0
const BACK := Color(0.05, 0.05, 0.08, 0.7)

var mode: int = EnemySizeDef.Bar.DAMAGED
var half_width := 28.0

var _health: Health
var _visible_left := 0.0
var _angry := false


func setup(p_mode: int, health: Health, width: float, y_offset: float) -> void:
	mode = p_mode
	_health = health
	half_width = width * 0.5
	position = Vector2(0.0, y_offset)
	z_index = 2
	if _health != null:
		_health.damaged.connect(_on_damaged)
	set_process(false)
	queue_redraw()


func _on_damaged(_amount: float, _remaining: float) -> void:
	_visible_left = SHOW_TIME
	if mode == EnemySizeDef.Bar.DAMAGED:
		set_process(true)
	queue_redraw()


func set_angry(value: bool) -> void:
	if _angry != value:
		_angry = value
		queue_redraw()


func is_shown() -> bool:
	if mode == EnemySizeDef.Bar.NEVER or _health == null or _health.is_dead:
		return false
	return mode == EnemySizeDef.Bar.ALWAYS or _visible_left > 0.0


func _process(delta: float) -> void:
	_visible_left -= delta
	if _visible_left <= 0.0:
		set_process(false)
	queue_redraw()


func _draw() -> void:
	if not is_shown():
		return
	var frac := _health.fraction()
	var w := half_width * 2.0
	var alpha := 1.0 if mode == EnemySizeDef.Bar.ALWAYS else clampf(_visible_left / 0.5, 0.0, 1.0)
	var fill := Palette.DANGER if _angry else Palette.GOLD
	fill.a = alpha
	draw_rect(Rect2(-half_width - 1.0, -1.0, w + 2.0, HEIGHT + 2.0), BACK)
	draw_rect(Rect2(-half_width, 0.0, w * frac, HEIGHT), fill)
