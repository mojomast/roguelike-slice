class_name HatchGate
extends Node
## Ground hatch: cycles closed -> open -> closed on its own timers and only
## lets the sibling Emitter fire while open. The aimed fan is the scene's
## Emitter (data/patterns/hatch_fan.tres). Deterministic, no RNG.

signal opened
signal closed

const DEFAULT_CLOSED_TIME := 2.5
const DEFAULT_OPEN_TIME := 1.5

@export var closed_time: float = DEFAULT_CLOSED_TIME
@export var open_time: float = DEFAULT_OPEN_TIME

var is_open := false

var _timer := 0.0
var _emitter: Emitter


func _ready() -> void:
	_emitter = _find_emitter()
	_sync_emitter()
	_timer = open_time if is_open else closed_time


func tick(dt: float, _world: WorldContext) -> void:
	if _emitter == null:
		_emitter = _find_emitter()
	_timer -= dt
	if _timer <= 0.0:
		_set_open(not is_open)


func _set_open(value: bool) -> void:
	is_open = value
	_timer = open_time if is_open else closed_time
	_sync_emitter()
	if is_open:
		opened.emit()
	else:
		closed.emit()


func _sync_emitter() -> void:
	if _emitter:
		_emitter.enabled = is_open


func _find_emitter() -> Emitter:
	var parent := get_parent()
	if parent is Entity:
		return (parent as Entity).get_component(Emitter) as Emitter
	return null
