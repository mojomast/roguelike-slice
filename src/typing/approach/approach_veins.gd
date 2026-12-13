class_name ApproachVeins
extends TypingApproach
## Level 3: a quadratic Bezier with a perpendicular bulge. Progress follows a
## heartbeat surge so the enemy rushes and eases without ever moving backwards.

## Depth of the surge: below 1 so arc length stays monotonic.
const SURGE := 0.5
## Seconds per heartbeat.
const PERIOD := 1.2
## Control-point offset as a fraction of the straight-line span.
const BULGE := 0.25
## Arc-length table resolution.
const SAMPLES := 64

var _p0 := Vector2.ZERO
var _p1 := Vector2.ZERO
var _p2 := Vector2.ZERO
var _curve := PackedVector2Array()
var _arc := PackedFloat32Array()
var _length := 0.0


func setup(p_spawn: Vector2, p_target: Vector2, p_seed: int) -> void:
	super.setup(p_spawn, p_target, p_seed)
	var span: Vector2 = p_target - p_spawn
	var length: float = span.length()
	if length <= 0.0:
		_p0 = p_target
		_p1 = p_target
		_p2 = p_target
		_length = 0.0
		_curve = PackedVector2Array([p_target])
		_arc = PackedFloat32Array([0.0])
		return
	var perpendicular: Vector2 = span.orthogonal() / length
	var side := 1.0 if _seed_pick("veins") == 0 else -1.0
	_p0 = p_spawn
	_p1 = (p_spawn + p_target) * 0.5 + perpendicular * length * BULGE * side
	_p2 = p_target
	_build_table()


func position_at(t: float) -> Vector2:
	var time: float = maxf(t, 0.0)
	if _length <= 0.0:
		return target
	var travelled: float = _advance_arc(time)
	if travelled >= _length:
		return target
	return _bezier(_u_at_arc(travelled))


## s(t) = speed * (t + SURGE * PERIOD / TAU * (1 - cos(TAU * t / PERIOD))).
func _advance_arc(t: float) -> float:
	var speed: float = base_speed * speed_mult
	var pulse: float = SURGE * PERIOD / TAU * (1.0 - cos(TAU * t / PERIOD))
	return _advance(t) + speed * pulse


func _build_table() -> void:
	_curve = PackedVector2Array()
	_arc = PackedFloat32Array()
	_curve.append(_bezier(0.0))
	_arc.append(0.0)
	var running := 0.0
	for i in range(1, SAMPLES + 1):
		var u: float = float(i) / float(SAMPLES)
		var point: Vector2 = _bezier(u)
		running += point.distance_to(_curve[i - 1])
		_curve.append(point)
		_arc.append(running)
	_length = running


func _u_at_arc(s: float) -> float:
	var lo := 0
	var last: int = _arc.size() - 1
	while lo < last - 1 and _arc[lo + 1] <= s:
		lo += 1
	var segment: float = _arc[lo + 1] - _arc[lo]
	var local := 0.0
	if segment > 0.0:
		local = (s - _arc[lo]) / segment
	return (float(lo) + local) / float(SAMPLES)


func _bezier(u: float) -> Vector2:
	var inv: float = 1.0 - u
	return inv * inv * _p0 + 2.0 * inv * u * _p1 + u * u * _p2
