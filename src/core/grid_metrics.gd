class_name GridMetrics
extends RefCounted
## Shared board geometry so view, effects and GPU FX agree on where a cell is
## without holding references to each other.

const GRID_SIZE := Vector2i(28, 14)
const CELL := 40.0
## Top-left of the board in viewport coordinates (viewport is 1280x720).
const BOARD_ORIGIN := Vector2(80.0, 118.0)

const DIRS: Array[Vector2i] = [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]


static func cell_center(cell: Vector2i) -> Vector2:
	return BOARD_ORIGIN + (Vector2(cell) + Vector2(0.5, 0.5)) * CELL


static func cell_rect(cell: Vector2i) -> Rect2:
	return Rect2(BOARD_ORIGIN + Vector2(cell) * CELL, Vector2(CELL, CELL))


static func board_rect() -> Rect2:
	return Rect2(BOARD_ORIGIN, Vector2(GRID_SIZE) * CELL)


static func in_bounds(cell: Vector2i, size: Vector2i = GRID_SIZE) -> bool:
	return cell.x >= 0 and cell.y >= 0 and cell.x < size.x and cell.y < size.y


static func wrap(cell: Vector2i, size: Vector2i = GRID_SIZE) -> Vector2i:
	return Vector2i(posmod(cell.x, size.x), posmod(cell.y, size.y))


static func manhattan(a: Vector2i, b: Vector2i) -> int:
	return absi(a.x - b.x) + absi(a.y - b.y)
