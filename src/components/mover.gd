class_name Mover
extends Node
## Moves its parent Node2D according to a MoveDef. Deterministic: depends
## only on elapsed time, the def and the player position.

@export var move: MoveDef
## Flip the vertical weave (mirrored formations).
@export var mirror: bool = false

var t := 0.0
var base_y := 0.0
## A behaviour driver sets this while it owns the body's position.
var held := false
var external_velocity := Vector2.ZERO
var _started := false
var _phase_t := 0.0
var _stage := 0
var _dash_dir := Vector2.ZERO


func set_move(m: MoveDef) -> void:
	move = m
	_phase_t = 0.0
	_stage = 0
	_started = false
	external_velocity = Vector2.ZERO


func apply_impulse(delta: Vector2) -> bool:
	if held or move == null or not delta.is_finite():
		return false
	external_velocity = (external_velocity + delta).limit_length(600.0)
	return true


func tick(dt: float, world: WorldContext) -> void:
	var body := get_parent() as Node2D
	if held or move == null or body == null:
		return
	if not _started:
		_started = true
		base_y = body.position.y
	t += dt
	_phase_t += dt
	var sign_y := -1.0 if mirror else 1.0
	var p := body.position
	match move.kind:
		MoveDef.Kind.LINEAR:
			p += move.velocity * dt
		MoveDef.Kind.SINE:
			p.x += move.velocity.x * dt
			base_y += move.velocity.y * dt
			p.y = base_y + sin(t * TAU * move.frequency) * move.amplitude * sign_y
		MoveDef.Kind.HOMING_Y:
			p.x += move.velocity.x * dt
			p.y = move_toward(p.y, world.player_pos.y, move.homing_rate * 60.0 * dt)
		MoveDef.Kind.STOP_AND_GO:
			if _stage == 0:
				p.x = maxf(move.stop_x, p.x + move.velocity.x * dt)
				if p.x <= move.stop_x:
					_stage = 1
					_phase_t = 0.0
			elif _stage == 1:
				p.y = base_y + sin(_phase_t * TAU * move.frequency) * move.amplitude * 0.25 * sign_y
				if _phase_t >= move.hold_time:
					_stage = 2
			else:
				p += move.exit_velocity * dt
		MoveDef.Kind.SCROLL:
			p.x -= world.scroll_speed * dt
			p += move.velocity * dt
		MoveDef.Kind.HOVER:
			if p.x > move.stop_x:
				p.x = maxf(move.stop_x, p.x + move.velocity.x * dt)
			else:
				p.x = move.stop_x + sin(t * TAU * move.frequency * 0.5) * move.amplitude * 0.3
				p.y = base_y + sin(t * TAU * move.frequency) * move.amplitude * sign_y
		MoveDef.Kind.DASH:
			if _stage == 0:
				p.x = maxf(move.stop_x, p.x + move.velocity.x * dt)
				if p.x <= move.stop_x:
					_stage = 1
					_phase_t = 0.0
			elif _stage == 1:
				p.y = base_y
				if _phase_t >= move.dash_delay:
					_dash_dir = world.player_pos - p
					_dash_dir = Vector2.LEFT if _dash_dir.length() < 0.001 else _dash_dir.normalized()
					_stage = 2
			else:
				p += _dash_dir * move.dash_speed * dt
		MoveDef.Kind.ZIGZAG:
			p.x += move.velocity.x * dt
			base_y += move.velocity.y * dt
			var triangle := 1.0 - 4.0 * absf(fposmod(t * move.frequency + 0.25, 1.0) - 0.5)
			p.y = base_y + triangle * move.amplitude * sign_y
		MoveDef.Kind.ORBIT:
			if _stage == 0:
				p.x = maxf(move.stop_x, p.x + move.velocity.x * dt)
				if p.x <= move.stop_x:
					_stage = 1
					_phase_t = 0.0
			elif _stage == 1:
				var angle := _phase_t * TAU * move.frequency
				p.x = move.stop_x + cos(angle) * move.amplitude
				p.y = base_y + sin(angle) * move.amplitude * sign_y
				if _phase_t >= move.hold_time:
					_stage = 2
			else:
				p += move.exit_velocity * dt
	p += external_velocity * dt
	external_velocity = external_velocity.move_toward(Vector2.ZERO, 300.0 * dt)
	body.position = p
