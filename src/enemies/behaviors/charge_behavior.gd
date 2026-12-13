class_name ChargeBehavior
extends EnemyBehavior
## Idles, telegraphs with zero velocity and no fire, dashes in a straight line
## at the player position captured when the telegraph ends, then recovers and
## reports done. The dash never steers, so it can be dodged.

enum Phase { IDLE, TELEGRAPH, DASH, RECOVER, DONE }

const DEFAULT_IDLE := 0.3
const DEFAULT_TELEGRAPH := 0.7
const DEFAULT_DASH_SPEED := 420.0
const DEFAULT_DASH_DISTANCE := 620.0
const DEFAULT_RECOVER := 0.4
const FALLBACK_DIR := Vector2.LEFT

var phase: int = Phase.IDLE
var _idle := DEFAULT_IDLE
var _telegraph := DEFAULT_TELEGRAPH
var _dash_speed := DEFAULT_DASH_SPEED
var _dash_distance := DEFAULT_DASH_DISTANCE
var _recover := DEFAULT_RECOVER
var _timer := 0.0
var _dashed := 0.0
var _dash_dir := FALLBACK_DIR


func reset() -> void:
	phase = Phase.IDLE
	_timer = 0.0
	_dashed = 0.0
	_dash_dir = FALLBACK_DIR


func _configure() -> void:
	_idle = maxf(_num("idle", DEFAULT_IDLE), 0.0)
	_telegraph = maxf(_num("telegraph", DEFAULT_TELEGRAPH), 0.0)
	_dash_speed = maxf(_num("dash_speed", DEFAULT_DASH_SPEED), 0.0)
	_dash_distance = maxf(_num("dash_distance", DEFAULT_DASH_DISTANCE), 0.0)
	_recover = maxf(_num("recover", DEFAULT_RECOVER), 0.0)


func step(ctx: Dictionary, dt: float) -> Dictionary:
	var pos: Vector2 = ctx.get("pos", Vector2.ZERO)
	var player_pos: Vector2 = ctx.get("player_pos", pos)
	match phase:
		Phase.IDLE:
			_timer += dt
			if _timer >= _idle:
				_enter(Phase.TELEGRAPH)
			return result(Vector2.ZERO, false, false)
		Phase.TELEGRAPH:
			_timer += dt
			if _timer >= _telegraph:
				_dash_dir = _direction_to(pos, player_pos)
				_timer = 0.0
				_dashed = 0.0
				phase = Phase.DASH
			return result(Vector2.ZERO, false, false)
		Phase.DASH:
			_dashed += _dash_speed * dt
			if _dashed >= _dash_distance:
				_enter(Phase.RECOVER)
				return result(Vector2.ZERO, false, false)
			return result(_dash_dir * _dash_speed, false, false)
		Phase.RECOVER:
			_timer += dt
			if _timer >= _recover:
				phase = Phase.DONE
			return result(Vector2.ZERO, false, false)
		_:
			return result(Vector2.ZERO, false, true)


func _enter(next_phase: int) -> void:
	phase = next_phase
	_timer = 0.0


func _direction_to(pos: Vector2, target: Vector2) -> Vector2:
	var delta := target - pos
	if delta.length() < 1.0:
		return FALLBACK_DIR
	return delta.normalized()
