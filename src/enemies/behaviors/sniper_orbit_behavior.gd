class_name SniperOrbitBehavior
extends RefCounted
## BHV-2: circles the player at a preferred radius and fires a slow aimed
## shot every `fire_interval` seconds.
##
## Contract for the later WIRE ticket: `step(ctx, dt) -> Dictionary` returns
## `{velocity: Vector2, fire: bool, done: bool}`. `ctx` exposes `position`,
## `player_pos` and (optionally) `bounds`. This class is standalone: it does
## not depend on EnemyBehavior or any node tree.

const DEFAULT_RADIUS := 200.0
const DEFAULT_PERIOD := 4.0
const DEFAULT_FIRE_INTERVAL := 2.0
const MIN_DT := 0.0001

var preferred_radius: float = DEFAULT_RADIUS
var orbit_period: float = DEFAULT_PERIOD
var fire_interval: float = DEFAULT_FIRE_INTERVAL

var _angle := 0.0
var _fire_timer := 0.0
var _started := false


func _init(radius: float = DEFAULT_RADIUS, period: float = DEFAULT_PERIOD,
		shot_every: float = DEFAULT_FIRE_INTERVAL) -> void:
	preferred_radius = maxf(radius, 0.0)
	orbit_period = maxf(period, MIN_DT)
	fire_interval = maxf(shot_every, MIN_DT)


func reset() -> void:
	_angle = 0.0
	_fire_timer = 0.0
	_started = false


func step(ctx: Object, dt: float) -> Dictionary:
	var position := _vec(ctx, &"position", Vector2.ZERO)
	var player := _vec(ctx, &"player_pos", position)
	if not _started:
		_started = true
		_angle = (position - player).angle()

	var omega := TAU / orbit_period
	_angle = wrapf(_angle + omega * dt, -PI, PI)
	var desired := player + Vector2(cos(_angle), sin(_angle)) * preferred_radius
	var velocity := (desired - position) / maxf(dt, MIN_DT)

	_fire_timer += dt
	var fire := false
	if _fire_timer >= fire_interval:
		_fire_timer -= fire_interval
		fire = true

	return {"velocity": velocity, "fire": fire, "done": false}


func _vec(ctx: Object, key: StringName, fallback: Vector2) -> Vector2:
	if ctx == null:
		return fallback
	var value: Variant = ctx.get(key)
	if value is Vector2:
		var out: Vector2 = value
		return out
	return fallback
