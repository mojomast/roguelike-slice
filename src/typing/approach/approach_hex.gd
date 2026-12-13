class_name ApproachHex
extends TypingApproach
## Level 5: the enemy hops cell to cell across a pointy-top hex grid. The
## target is a cell centre and every hop lands exactly on a cell centre; each
## hop eases with a smoothstep, then rests before the next one.

## Hex circumradius in px (centre to corner).
const HEX := 48.0
## Seconds per hop, including the rest.
const HOP := 0.7
## Fraction of a hop spent moving.
const MOVE_FRACTION := 0.7

## Axial neighbour offsets for a pointy-top grid.
const DIRECTIONS: Array[Vector2i] = [
	Vector2i(1, 0),
	Vector2i(1, -1),
	Vector2i(0, -1),
	Vector2i(-1, 0),
	Vector2i(-1, 1),
	Vector2i(0, 1),
]

var _cells := PackedVector2Array()


func setup(p_spawn: Vector2, p_target: Vector2, p_seed: int) -> void:
	super.setup(p_spawn, p_target, p_seed)
	var cell: Vector2i = _pixel_to_axial(p_spawn - p_target)
	spawn = p_target + _axial_to_pixel(cell)
	_cells = PackedVector2Array([spawn])
	var q: int = cell.x
	var r: int = cell.y
	var guard := 0
	while (q != 0 or r != 0) and guard < 1024:
		guard += 1
		var best_q: int = q
		var best_r: int = r
		var best_distance := INF
		for direction in DIRECTIONS:
			var nq: int = q + direction.x
			var nr: int = r + direction.y
			var centre: Vector2 = p_target + _axial_to_pixel(Vector2i(nq, nr))
			var distance: float = centre.distance_squared_to(p_target)
			if distance < best_distance - 1e-9:
				best_distance = distance
				best_q = nq
				best_r = nr
		q = best_q
		r = best_r
		_cells.append(p_target + _axial_to_pixel(Vector2i(q, r)))
	if _cells[_cells.size() - 1] != target:
		_cells.append(target)


func position_at(t: float) -> Vector2:
	var time: float = maxf(t, 0.0)
	if _cells.size() <= 1:
		return target
	var hop: int = int(floor(time / HOP))
	if hop >= _cells.size() - 1:
		return target
	var phase: float = (time - float(hop) * HOP) / HOP
	var k := 1.0
	if phase < MOVE_FRACTION:
		k = _smoothstep(phase / MOVE_FRACTION)
	return _cells[hop].lerp(_cells[hop + 1], k)


func waypoints() -> PackedVector2Array:
	return _cells.duplicate()


func _pixel_to_axial(p: Vector2) -> Vector2i:
	var fq: float = (sqrt(3.0) / 3.0 * p.x - p.y / 3.0) / HEX
	var fr: float = (2.0 / 3.0 * p.y) / HEX
	var fs: float = -fq - fr
	var rq: float = roundf(fq)
	var rr: float = roundf(fr)
	var rs: float = roundf(fs)
	var dq: float = absf(rq - fq)
	var dr: float = absf(rr - fr)
	var ds: float = absf(rs - fs)
	if dq > dr and dq > ds:
		rq = -rr - rs
	elif dr > ds:
		rr = -rq - rs
	return Vector2i(int(rq), int(rr))


func _axial_to_pixel(cell: Vector2i) -> Vector2:
	var x: float = HEX * sqrt(3.0) * (float(cell.x) + float(cell.y) * 0.5)
	var y: float = HEX * 1.5 * float(cell.y)
	return Vector2(x, y)
