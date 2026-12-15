class_name HumanIntent
extends RefCounted
## Reads keyboard/gamepad input. The power button is buffered for a few
## ticks so a press just before a capsule lands still counts.

const POWER_BUFFER_TICKS := 6

var _power_buffer := 0
var _fire_latched := false
var auto_fire := true
## The live ship follows the pause-menu settings. Tests leave this off and drive `auto_fire` directly.
var follow_settings := false
## Parallel to the power tick-buffer. Dash and bomb read it. Fire stays on the
## settings toggle below, so there is one latch.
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
	var auto := auto_fire
	if follow_settings:
		auto = Settings.instance().auto_fire
	var fire_rose := _sync_action(&"fire", now)
	for action in [&"dash", &"bomb", &"power", &"parry", &"weapon_swap"]:
		_sync_action(action, now)
	var fire := Input.is_action_pressed("fire") or auto
	if follow_settings and AccessibilityOptions.fire_is_toggle():
		if fire_rose:
			_fire_latched = not _fire_latched
		fire = _fire_latched or auto
	var intent := PlayerIntent.make(move, fire, power)
	intent.dash = input_buffer.consume(&"dash", now)
	intent.bomb = input_buffer.consume(&"bomb", now)
	intent.parry = input_buffer.consume(&"parry", now)
	intent.swap = input_buffer.consume(&"weapon_swap", now)
	intent.lock_on = _action_down(&"lock_on")
	intent.charge = _action_down(&"charge")
	intent.focus = _action_down(&"focus")
	intent.overdrive = _sync_action(&"overdrive", now)
	return intent


func _action_down(action: StringName) -> bool:
	return InputMap.has_action(action) and Input.is_action_pressed(action)


func _sync_action(action: StringName, now: float) -> bool:
	if not InputMap.has_action(action):
		return false
	var down := Input.is_action_pressed(action)
	var was: bool = bool(_down.get(action, false))
	var rose := down and not was
	if rose:
		input_buffer.press(action, now)
	elif not down and was:
		input_buffer.release(action, now)
	_down[action] = down
	return rose
