class_name MoveDef
extends Resource
## Movement recipe for a Mover. Velocities are px/s; x speeds are usually
## negative (enemies fly in from the right).

enum Kind {
	LINEAR, ## constant velocity
	SINE, ## velocity.x plus vertical sine weave
	HOMING_Y, ## drifts left while steering its y towards the player
	STOP_AND_GO, ## flies to stop_x, holds for hold_time, then leaves
	SCROLL, ## rides the terrain at the stage scroll speed (turrets)
	HOVER, ## flies to stop_x and hovers there with a slow figure-eight (bosses)
	DASH, ## flies to stop_x, holds dash_delay, then charges at the player
	ZIGZAG, ## velocity.x plus a sharp-turning vertical triangle weave
	ORBIT, ## flies to stop_x, circles it for hold_time, then leaves
}

@export var kind: Kind = Kind.LINEAR
@export var velocity: Vector2 = Vector2(-220, 0)
@export var amplitude: float = 60.0
@export var frequency: float = 1.2
@export var homing_rate: float = 1.5
@export var stop_x: float = 900.0
@export var hold_time: float = 2.0
@export var exit_velocity: Vector2 = Vector2(-260, 0)
## DASH: charge speed after the hold (px/s).
@export var dash_speed: float = 700.0
## DASH: seconds parked at stop_x before locking on and charging.
@export var dash_delay: float = 0.6
