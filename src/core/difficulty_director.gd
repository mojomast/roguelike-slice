class_name DifficultyDirector
extends RefCounted
## Dynamic-difficulty helper for Shotty Pew Pew 2. Off by default: an opted-in
## run records kills, grazes, damage and deaths, and the director eases a
## normalised intensity inside [MIN_INTENSITY, MAX_INTENSITY]. Multipliers are
## simple lerps from that intensity. Pure data; the caller owns the RNG and
## the clock, so a run stays deterministic (tick() advances by dt only).

## How far back in simulated time an event still counts.
const WINDOW_S := 8.0
const MIN_INTENSITY := 0.0
const MAX_INTENSITY := 1.0
## Exponential-approach rate, per second, toward the target intensity.
const APPROACH_RATE := 3.0

## Weight each event adds to the rolling-window pressure.
const KILL_WEIGHT := 0.20
const GRAZE_WEIGHT := 0.02
const DAMAGE_WEIGHT := 0.25

## A death removes this much intensity immediately and blocks a rise for
## GRACE_S seconds.
const DEATH_STEP := 0.35
const GRACE_S := 4.0

## A clean streak (time since damage or death) adds this bonus, capped.
const STREAK_RATE := 0.05
const STREAK_MAX_BONUS := 0.30

## Output ranges. intensity() is 0 -> min, 1 -> max.
const SPAWN_RATE_MIN := 1.0
const SPAWN_RATE_MAX := 1.8
const BULLET_SPEED_MIN := 1.0
const BULLET_SPEED_MAX := 1.3
const DROP_BONUS_MIN := 0.0
const DROP_BONUS_MAX := 0.25

var enabled := false

var _intensity := MIN_INTENSITY
## Rolling window of live events as (age_s, weight).
var _events: Array[Vector2] = []
var _grace := 0.0
var _clean_time := 0.0


## Current normalised difficulty, always inside the exposed bounds.
func intensity() -> float:
	return clampf(_intensity, MIN_INTENSITY, MAX_INTENSITY)


func on_kill() -> void:
	if not enabled:
		return
	_record(KILL_WEIGHT)


func on_graze() -> void:
	if not enabled:
		return
	_record(GRAZE_WEIGHT)


func on_damage_taken() -> void:
	if not enabled:
		return
	_record(-DAMAGE_WEIGHT)
	_clean_time = 0.0


func on_death() -> void:
	if not enabled:
		return
	_clean_time = 0.0
	_grace = GRACE_S
	_intensity = maxf(MIN_INTENSITY, _intensity - DEATH_STEP)


func tick(dt: float) -> void:
	if not enabled:
		_intensity = MIN_INTENSITY
		_events.clear()
		_grace = 0.0
		_clean_time = 0.0
		return
	if dt <= 0.0:
		return

	_age_events(dt)
	_clean_time += dt
	if _grace > 0.0:
		_grace = maxf(0.0, _grace - dt)

	var target := _target_intensity()
	if _grace > 0.0:
		target = minf(target, _intensity)
	var blend := 1.0 - exp(-APPROACH_RATE * dt)
	_intensity = clampf(lerpf(_intensity, target, blend), MIN_INTENSITY, MAX_INTENSITY)


func spawn_rate_mult() -> float:
	if not enabled:
		return 1.0
	return lerpf(SPAWN_RATE_MIN, SPAWN_RATE_MAX, intensity())


func bullet_speed_mult() -> float:
	if not enabled:
		return 1.0
	return lerpf(BULLET_SPEED_MIN, BULLET_SPEED_MAX, intensity())


func drop_bonus() -> float:
	if not enabled:
		return 0.0
	return lerpf(DROP_BONUS_MIN, DROP_BONUS_MAX, intensity())


func _record(weight: float) -> void:
	_events.append(Vector2(0.0, weight))


func _age_events(dt: float) -> void:
	var i := _events.size() - 1
	while i >= 0:
		var event := _events[i]
		event.x += dt
		if event.x > WINDOW_S:
			_events.remove_at(i)
		else:
			_events[i] = event
		i -= 1


func _target_intensity() -> float:
	var pressure := 0.0
	for event in _events:
		pressure += event.y
	var streak := minf(STREAK_MAX_BONUS, _clean_time * STREAK_RATE)
	return clampf(pressure + streak, MIN_INTENSITY, MAX_INTENSITY)
