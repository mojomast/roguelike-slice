class_name PlayerIntent
extends RefCounted
## One tick of player intent, from a human or the autopilot.

var move := Vector2.ZERO
var fire := false
## Edge-triggered: buy the highlighted power-bar slot this tick.
var power := false
## Edge-triggered active abilities. The autopilot leaves both false.
var dash := false
var bomb := false


static func make(p_move: Vector2, p_fire: bool, p_power: bool) -> PlayerIntent:
	var i := PlayerIntent.new()
	i.move = p_move
	i.fire = p_fire
	i.power = p_power
	return i
