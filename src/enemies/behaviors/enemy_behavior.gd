class_name EnemyBehavior
extends RefCounted
## Standalone enemy AI state machine. Behaviours are pure: they read a context
## dictionary and return the next intent, so they can be unit-tested without a
## scene. `ctx` carries pos, player_pos, bounds (Rect2) and a seeded rng.
## The base behaviour holds still and never fires; subclasses override `step`.

const KEY_VELOCITY := "velocity"
const KEY_FIRE := "fire"
const KEY_DONE := "done"

var _params: Dictionary = {}


## Configures the behaviour from data. Unknown keys are ignored, so callers
## can share one params dictionary across behaviours.
func setup(params: Dictionary) -> void:
	_params = params.duplicate(true)
	_configure()


## One fixed-step decision. Never mutates ctx and never reads the wall clock.
func step(_ctx: Dictionary, _dt: float) -> Dictionary:
	return result(Vector2.ZERO, false, false)


## Clears transient state so one instance can drive a fresh enemy.
func reset() -> void:
	pass


## The one shape every behaviour returns.
static func result(velocity: Vector2, fire: bool, done: bool) -> Dictionary:
	return {KEY_VELOCITY: velocity, KEY_FIRE: fire, KEY_DONE: done}


## Reads params once per setup; subclasses override.
func _configure() -> void:
	pass


func _num(key: String, fallback: float) -> float:
	return float(_params.get(key, fallback))


func _flag(key: String, fallback: bool) -> bool:
	return bool(_params.get(key, fallback))
