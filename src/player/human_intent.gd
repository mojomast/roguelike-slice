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


func read(_world: WorldContext, can_activate: bool) -> PlayerIntent:
	var move := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	if Input.is_action_just_pressed("power"):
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
	var fire := Input.is_action_pressed("fire") or auto
	if follow_settings and AccessibilityOptions.fire_is_toggle():
		if Input.is_action_just_pressed("fire"):
			_fire_latched = not _fire_latched
		fire = _fire_latched or auto
	return PlayerIntent.make(move, fire, power)
