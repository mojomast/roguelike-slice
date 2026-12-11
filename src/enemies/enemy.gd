class_name Enemy
extends RefCounted
## Plain data for one enemy on the board. Behaviour lives in EnemyAI.

enum Kind { CHASER, PATROLLER }

var kind: Kind
var cell: Vector2i
var dir: Vector2i
## Simulation ticks between moves; lower is faster.
var move_interval: int
var _cooldown: int


func _init(p_kind: Kind, p_cell: Vector2i, p_dir: Vector2i = Vector2i.RIGHT, p_interval: int = 2) -> void:
	kind = p_kind
	cell = p_cell
	dir = p_dir
	move_interval = maxi(1, p_interval)
	_cooldown = move_interval


## Counts down one tick; true when the enemy should act this tick.
func ready_to_move() -> bool:
	_cooldown -= 1
	if _cooldown <= 0:
		_cooldown = move_interval
		return true
	return false


func kind_name() -> String:
	return Kind.keys()[kind].to_lower()
