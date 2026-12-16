class_name PlayerIntent
extends RefCounted
## One tick of player intent, from a human or the autopilot.

var move := Vector2.ZERO
var fire := false
## Edge-triggered: buy the highlighted power-bar slot this tick.
var power := false
## Edge-triggered active abilities. The autopilot leaves these false.
var dash := false
var bomb := false
## Edge-triggered parry. The autopilot leaves it false.
var parry := false
## Held actions. Lock-on charges while held; charge completes a HoldAction volley.
var lock_on := false
var charge := false
var focus := false
## Edge-triggered: request Overdrive once per press.
var overdrive := false
## Edge-triggered. Exchanges the two weapon builds. The autopilot leaves it false.
var swap := false


static func make(p_move: Vector2, p_fire: bool, p_power: bool) -> PlayerIntent:
	var i := PlayerIntent.new()
	i.move = p_move
	i.fire = p_fire
	i.power = p_power
	return i
