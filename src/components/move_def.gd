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
}

@export var kind: Kind = Kind.LINEAR
@export var velocity: Vector2 = Vector2(-220, 0)
@export var amplitude: float = 60.0
@export var frequency: float = 1.2
@export var homing_rate: float = 1.5
@export var stop_x: float = 900.0
@export var hold_time: float = 2.0
@export var exit_velocity: Vector2 = Vector2(-260, 0)
