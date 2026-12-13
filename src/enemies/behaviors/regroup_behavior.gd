class_name RegroupBehavior
extends RefCounted
## BHV-2: when `ctx.hp_ratio` falls below `hurt_threshold`, retreats toward
## `ctx.retreat_pos` at `base_speed * speed_multiplier`, then returns to its
## birth position at `base_speed`. It never heals: it only reads hp_ratio.
##
## Contract for the later WIRE ticket: `step(ctx, dt) -> Dictionary` returns
## `{velocity: Vector2, fire: bool, done: bool}`. `ctx` exposes `position`,
## `hp_ratio`, `retreat_pos` and (optionally) `bounds`.

enum State { ADVANCE, RETREAT, RETURN }

const DEFAULT_THRESHOLD := 0.35
const DEFAULT_SPEED_MULTIPLIER := 1.8
const DEFAULT_BASE_SPEED := 160.0
const DEFAULT_ARRIVAL_RADIUS := 10.0

var hurt_threshold: float = DEFAULT_THRESHOLD
var speed_multiplier: float = DEFAULT_SPEED_MULTIPLIER
var base_speed: float = DEFAULT_BASE_SPEED
var arrival_radius: float = DEFAULT_ARRIVAL_RADIUS
## Velocity used once the retreat/return cycle is over.
var cruise_velocity: Vector2 = Vector2.ZERO

var _state: State = State.ADVANCE
var _home := Vector2.ZERO
var _started := false
var _hurt_latched := false


func _init(threshold: float = DEFAULT_THRESHOLD,
		multiplier: float = DEFAULT_SPEED_MULTIPLIER,
		speed: float = DEFAULT_BASE_SPEED) -> void:
	hurt_threshold = clampf(threshold, 0.0, 1.0)
	speed_multiplier = maxf(multiplier, 0.0)
	base_speed = maxf(speed, 0.0)


func reset() -> void:
	_state = State.ADVANCE
	_started = false
	_hurt_latched = false


func state() -> State:
	return _state


func step(ctx: Object, dt: float) -> Dictionary:
	var position := _vec(ctx, &"position", Vector2.ZERO)
	if not _started:
		_started = true
		_home = position

	var hp_ratio := _float(ctx, &"hp_ratio", 1.0)
	if hp_ratio >= hurt_threshold:
		_hurt_latched = false
	elif not _hurt_latched and _state == State.ADVANCE:
		_hurt_latched = true
		_state = State.RETREAT

	var velocity := cruise_velocity
	match _state:
		State.RETREAT:
			var retreat := _vec(ctx, &"retreat_pos", position)
			var to_retreat := retreat - position
			if to_retreat.length() <= arrival_radius:
				_state = State.RETURN
			else:
				velocity = to_retreat.normalized() * (base_speed * speed_multiplier)
		State.RETURN:
			var to_home := _home - position
			if to_home.length() <= arrival_radius:
				_state = State.ADVANCE
			else:
				velocity = to_home.normalized() * base_speed
		State.ADVANCE:
			velocity = cruise_velocity

	return {"velocity": velocity, "fire": false, "done": false}


func _vec(ctx: Object, key: StringName, fallback: Vector2) -> Vector2:
	if ctx == null:
		return fallback
	var value: Variant = ctx.get(key)
	if value is Vector2:
		var out: Vector2 = value
		return out
	return fallback


func _float(ctx: Object, key: StringName, fallback: float) -> float:
	if ctx == null:
		return fallback
	var value: Variant = ctx.get(key)
	if value is float or value is int:
		var out: float = value
		return out
	return fallback
