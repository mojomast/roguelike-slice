class_name GhostTrail
extends RefCounted
## GHOST-1: a standalone recording of the player's path for a best-run ghost.
##
## Callers own the clock and the position: record(t, pos) samples on a fixed
## rate, position_at(t) replays with linear interpolation and to_packed() turns
## the path into a compact, quantised, delta-encoded blob. Nothing here reads
## the global RNG, the wall clock or the scene tree, so it is deterministic and
## safe in headless tests and on the results/replay screens.

## A sample is stored no more often than this, in seconds.
const SAMPLE_DT := 0.05
## Hard ceiling on stored samples; later samples are ignored and flag truncation.
const MAX_SAMPLES := 6000
## Positions are quantised to this many pixels per step when packed.
const QUANT := 4.0
## Guards the fixed-rate comparison against float rounding between equal steps.
const TIME_EPSILON := 0.000001

var _times: PackedFloat32Array = PackedFloat32Array()
var _positions: PackedVector2Array = PackedVector2Array()
var _next_time := 0.0
var _truncated := false


## Adds a sample if at least SAMPLE_DT has elapsed since the last one. The first
## sample is always kept. Once MAX_SAMPLES is reached everything after it is
## dropped and truncated() reports true.
func record(t: float, pos: Vector2) -> void:
	if _truncated:
		return
	if _positions.size() >= MAX_SAMPLES:
		_truncated = true
		return
	if not _positions.is_empty() and t + TIME_EPSILON < _next_time:
		return
	_times.append(t)
	_positions.append(pos)
	_next_time = t + SAMPLE_DT


## Position on the recorded path at t, linearly interpolated between samples and
## clamped to the first/last sample outside the recording window.
func position_at(t: float) -> Vector2:
	if _positions.is_empty():
		return Vector2.ZERO
	if t <= _times[0]:
		return _positions[0]
	var last := _times.size() - 1
	if t >= _times[last]:
		return _positions[last]
	var lo := 0
	var hi := last
	while hi - lo > 1:
		var mid := (lo + hi) >> 1
		if _times[mid] <= t:
			lo = mid
		else:
			hi = mid
	var span := _times[hi] - _times[lo]
	if span <= 0.0:
		return _positions[lo]
	return _positions[lo].lerp(_positions[hi], (t - _times[lo]) / span)


## Span from the first to the last stored sample, in seconds.
func duration() -> float:
	if _times.size() < 2:
		return 0.0
	return _times[_times.size() - 1] - _times[0]


## True once the sample cap has been hit and later samples are being ignored.
func truncated() -> bool:
	return _truncated


## Number of stored samples.
func sample_count() -> int:
	return _positions.size()


## Compact serialisation: sample count, base time and delta-encoded quantised
## positions. Empty trails pack to an empty byte array.
func to_packed() -> PackedByteArray:
	var out := PackedByteArray()
	if _positions.is_empty():
		return out
	_write_varint(out, _positions.size())
	var base_offset := out.size()
	out.resize(base_offset + 4)
	out.encode_float(base_offset, _times[0])
	var prev_x := 0
	var prev_y := 0
	for i in _positions.size():
		var qx := int(round(_positions[i].x / QUANT))
		var qy := int(round(_positions[i].y / QUANT))
		if i == 0:
			_write_varint(out, _zigzag(qx))
			_write_varint(out, _zigzag(qy))
		else:
			_write_varint(out, _zigzag(qx - prev_x))
			_write_varint(out, _zigzag(qy - prev_y))
		prev_x = qx
		prev_y = qy
	return out


## Rebuilds a trail from to_packed() output. Malformed or empty input yields an
## empty trail rather than an error.
static func from_packed(bytes: PackedByteArray) -> GhostTrail:
	var trail := GhostTrail.new()
	if bytes.is_empty():
		return trail
	var cursor: Array[int] = [0]
	var count := _read_varint(bytes, cursor)
	if count <= 0 or count > MAX_SAMPLES:
		return trail
	if cursor[0] + 4 > bytes.size():
		return trail
	var base := bytes.decode_float(cursor[0])
	cursor[0] += 4
	var prev_x := 0
	var prev_y := 0
	for i in count:
		var zx := _read_varint(bytes, cursor)
		var zy := _read_varint(bytes, cursor)
		if zx < 0 or zy < 0:
			break
		var qx := _unzigzag(zx)
		var qy := _unzigzag(zy)
		prev_x = qx if i == 0 else prev_x + qx
		prev_y = qy if i == 0 else prev_y + qy
		trail._times.append(base + float(i) * SAMPLE_DT)
		trail._positions.append(Vector2(prev_x * QUANT, prev_y * QUANT))
	if not trail._times.is_empty():
		trail._next_time = trail._times[trail._times.size() - 1] + SAMPLE_DT
	return trail


static func _zigzag(value: int) -> int:
	return (value << 1) ^ (value >> 63)


static func _unzigzag(value: int) -> int:
	return (value >> 1) ^ -(value & 1)


static func _write_varint(out: PackedByteArray, value: int) -> void:
	var v := value
	while v >= 0x80:
		out.append((v & 0x7F) | 0x80)
		v = v >> 7
	out.append(v & 0x7F)


static func _read_varint(bytes: PackedByteArray, cursor: Array[int]) -> int:
	var shift := 0
	var result := 0
	while cursor[0] < bytes.size():
		var byte := int(bytes[cursor[0]])
		cursor[0] += 1
		result |= (byte & 0x7F) << shift
		if (byte & 0x80) == 0:
			return result
		shift += 7
		if shift > 63:
			break
	return -1
