class_name ArenaLayout
extends RefCounted
## Output of ArenaGenerator: static walls plus spawn points for one round.

var size: Vector2i
var walls: Dictionary = {} # Vector2i -> true
var snake_spawn: Vector2i
var snake_dir: Vector2i = Vector2i.RIGHT
var enemy_spawns: Array[Vector2i] = []


func is_wall(cell: Vector2i) -> bool:
	return walls.has(cell)


func free_cells() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for y in size.y:
		for x in size.x:
			var c := Vector2i(x, y)
			if not walls.has(c):
				out.append(c)
	return out
