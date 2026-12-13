class_name ApproachLattice
extends TypingApproach
## Level 2 (girders): a Manhattan staircase. The path alternates horizontal
## and vertical legs of LEG px toward the target; the seed picks which axis
## goes first. No leg is ever diagonal.

const LEG := 90.0

var _points := PackedVector2Array()
var _cumulative := PackedFloat32Array()
var _total := 0.0


func setup(p_spawn: Vector2, p_target: Vector2, p_seed: int) -> void:
	super.setup(p_spawn, p_target, p_seed)
	_build_path()


func position_at(t: float) -> Vector2:
	var time: float = maxf(t, 0.0)
	if _total <= 0.0:
		return target
	var travelled: float = _advance(time)
	if travelled >= _total:
		return target
	var i := 0
	var last: int = _cumulative.size() - 1
	while i < last - 1 and _cumulative[i + 1] <= travelled:
		i += 1
	var leg_length: float = _cumulative[i + 1] - _cumulative[i]
	var local := 0.0
	if leg_length > 0.0:
		local = (travelled - _cumulative[i]) / leg_length
	return _points[i].lerp(_points[i + 1], local)


func waypoints() -> PackedVector2Array:
	return _points.duplicate()


func _build_path() -> void:
	_points = PackedVector2Array([spawn])
	_cumulative = PackedFloat32Array([0.0])
	_total = 0.0
	var pos: Vector2 = spawn
	# 0 walks x first, 1 walks y first.
	var axis: int = _seed_pick("lattice")
	var guard := 0
	while pos.distance_squared_to(target) > 1e-12 and guard < 4096:
		guard += 1
		var remaining: Vector2 = target - pos
		if axis == 0 and absf(remaining.x) <= 0.0001:
			axis = 1
			continue
		if axis == 1 and absf(remaining.y) <= 0.0001:
			axis = 0
			continue
		var step := 0.0
		if axis == 0:
			step = clampf(remaining.x, -LEG, LEG)
			pos.x += step
		else:
			step = clampf(remaining.y, -LEG, LEG)
			pos.y += step
		_total += absf(step)
		_points.append(pos)
		_cumulative.append(_total)
		axis = 1 - axis
	if _points[_points.size() - 1] != target:
		_total += _points[_points.size() - 1].distance_to(target)
		_points.append(target)
		_cumulative.append(_total)
