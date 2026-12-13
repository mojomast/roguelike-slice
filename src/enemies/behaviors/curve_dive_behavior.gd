class_name CurveDiveBehavior
extends RefCounted
## BHV-2: follows a quadratic Bezier from the spawn position, through a
## control point, to the player's position captured on the first step.
## Reports `done` once it has entered and then left the play bounds.
##
## Contract for the later WIRE ticket: `step(ctx, dt) -> Dictionary` returns
## `{velocity: Vector2, fire: bool, done: bool}`. `ctx` exposes `position`,
## `player_pos` and (optionally) `bounds`.

const DEFAULT_DURATION := 1.6
const DEFAULT_CONTROL_OFFSET := Vector2(-180.0, -160.0)
## Used only when the context carries no bounds.
const FALLBACK_BOUNDS := Rect2(-100000.0, -100000.0, 200000.0, 200000.0)
const MIN_DT := 0.0001

var duration: float = DEFAULT_DURATION
var control_offset: Vector2 = DEFAULT_CONTROL_OFFSET

var _start := Vector2.ZERO
var _target := Vector2.ZERO
var _control := Vector2.ZERO
var _elapsed := 0.0
var _started := false
var _entered_bounds := false


func _init(dive_duration: float = DEFAULT_DURATION,
		arc_offset: Vector2 = DEFAULT_CONTROL_OFFSET) -> void:
	duration = maxf(dive_duration, MIN_DT)
	control_offset = arc_offset


func reset() -> void:
	_elapsed = 0.0
	_started = false
	_entered_bounds = false


func step(ctx: Object, dt: float) -> Dictionary:
	var position := _vec(ctx, &"position", Vector2.ZERO)
	if not _started:
		_started = true
		_start = position
		_target = _vec(ctx, &"player_pos", position)
		_control = (_start + _target) * 0.5 + control_offset

	_elapsed += dt
	var t := clampf(_elapsed / duration, 0.0, 1.0)
	var next := _bezier(_start, _control, _target, t)
	var velocity := (next - position) / maxf(dt, MIN_DT)

	var bounds := _rect(ctx, &"bounds", FALLBACK_BOUNDS)
	if bounds.has_point(next):
		_entered_bounds = true
	var done := _entered_bounds and not bounds.has_point(next)

	return {"velocity": velocity, "fire": false, "done": done}


func _bezier(a: Vector2, b: Vector2, c: Vector2, t: float) -> Vector2:
	var u := 1.0 - t
	return a * (u * u) + b * (2.0 * u * t) + c * (t * t)


func _vec(ctx: Object, key: StringName, fallback: Vector2) -> Vector2:
	if ctx == null:
		return fallback
	var value: Variant = ctx.get(key)
	if value is Vector2:
		var out: Vector2 = value
		return out
	return fallback


func _rect(ctx: Object, key: StringName, fallback: Rect2) -> Rect2:
	if ctx == null:
		return fallback
	var value: Variant = ctx.get(key)
	if value is Rect2:
		var out: Rect2 = value
		return out
	return fallback
