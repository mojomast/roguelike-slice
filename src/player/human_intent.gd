class_name HumanIntent
extends RefCounted
## Reads keyboard/gamepad input. The power button is buffered for a few
## ticks so a press just before a capsule lands still counts.

const POWER_BUFFER_TICKS := 6

var _power_buffer := 0
var auto_fire := true
## Parallel to the power tick-buffer. Dash, bomb and the fire toggle read it.
var input_buffer := InputBuffer.new()
var _down: Dictionary = {}


func read(world: WorldContext, can_activate: bool) -> PlayerIntent:
	var now := world.time if world != null else 0.0
	var move := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	if InputMap.has_action("power") and Input.is_action_just_pressed("power"):
		_power_buffer = POWER_BUFFER_TICKS
	var power := false
	if _power_buffer > 0:
		_power_buffer -= 1
		if can_activate:
			power = true
			_power_buffer = 0
	var toggle_fire := (not auto_fire) and AccessibilityOptions.live().hold_to_fire_toggle
	input_buffer.set_toggle_mode(&"fire", toggle_fire)
	var actions: Array[StringName] = [&"fire", &"dash", &"bomb", &"power"]
	for action in actions:
		_sync_action(action, now)
	var fire := input_buffer.is_held(&"fire") if toggle_fire else (Input.is_action_pressed("fire") or auto_fire)
	var intent := PlayerIntent.make(move, fire, power)
	intent.dash = input_buffer.consume(&"dash", now)
	intent.bomb = input_buffer.consume(&"bomb", now)
	return intent


func _sync_action(action: StringName, now: float) -> void:
	if not InputMap.has_action(action):
		return
	var down := Input.is_action_pressed(action)
	var was: bool = bool(_down.get(action, false))
	if down and not was:
		input_buffer.press(action, now)
	elif not down and was:
		input_buffer.release(action, now)
	_down[action] = down
