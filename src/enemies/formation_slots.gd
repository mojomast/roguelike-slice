class_name FormationSlots
extends RefCounted
## Classic shmup formation / convoy positioning, standalone and deterministic.
## Slot 0 is the leader; other slots are either fixed offsets from the leader
## (line, v, ring) or trail the leader's recorded path (snake). Time is always
## passed in by the caller so tests and gameplay share the same clock.

## Seconds a snake follower trails behind the slot ahead of it.
const FOLLOW_DELAY_S := 0.08
## Seconds of leader path kept for snake followers.
const HISTORY_MAX_S := 2.0
## Hard cap on stored leader samples, so memory stays bounded even at a high
## sample rate.
const HISTORY_MAX_POINTS := 256

const SHAPES: Array[String] = ["line", "v", "ring", "snake"]

var shape: String = "line"
var count: int = 0
var spacing: float = 32.0

var _leader: Vector2 = Vector2.ZERO
var _leader_t: float = 0.0
var _hist_t: Array[float] = []
var _hist_pos: Array[Vector2] = []
var _alive: Array[bool] = []


func configure(new_shape: String, new_count: int, new_spacing: float) -> void:
	shape = new_shape if new_shape in SHAPES else "line"
	count = maxi(new_count, 0)
	spacing = new_spacing
	_leader = Vector2.ZERO
	_leader_t = 0.0
	_hist_t.clear()
	_hist_pos.clear()
	_alive.clear()
	_alive.resize(count)
	_alive.fill(true)


## Stores the leader position at `now_s`, trimming old samples so the history
## stays bounded. Safe to call every fixed step.
func record_leader(pos: Vector2, now_s: float) -> void:
	_leader = pos
	_leader_t = now_s
	if not _hist_t.is_empty() and _hist_t[_hist_t.size() - 1] == now_s:
		_hist_pos[_hist_pos.size() - 1] = pos
	else:
		_hist_t.append(now_s)
		_hist_pos.append(pos)
	_prune()


## Position of slot `i` at `now_s`. Snake followers sample the leader path at
## `now_s - i * FOLLOW_DELAY_S`; the fixed shapes offset from the current
## leader.
func slot_position(i: int, now_s: float) -> Vector2:
	if i <= 0:
		return _leader
	match shape:
		"line":
			return _leader + Vector2(spacing * float(i), 0.0)
		"v":
			var layer := float((i + 1) >> 1)
			var side := 1.0 if i % 2 == 1 else -1.0
			return _leader + Vector2(spacing * layer, side * spacing * layer)
		"ring":
			if count <= 1:
				return _leader
			var angle := TAU * float(i - 1) / float(count - 1)
			return _leader + Vector2(cos(angle), sin(angle)) * spacing
		"snake":
			return _sample(now_s - float(i) * FOLLOW_DELAY_S)
	return _leader


## Number of leader samples currently stored (bounded by HISTORY_MAX_*).
func history_size() -> int:
	return _hist_t.size()


## Marks slot `i` dead. Dead slots keep their index until close_gaps(true).
func kill(i: int) -> void:
	if i >= 0 and i < _alive.size():
		_alive[i] = false


## Alive slot indices in ascending order.
func alive_slots() -> Array[int]:
	var out: Array[int] = []
	for i in _alive.size():
		if _alive[i]:
			out.append(i)
	return out


## With `compact` true, survivors are reassigned to the front slots (0..n-1),
## closing any gaps left by kills. With false this is a no-op.
func close_gaps(compact: bool = true) -> void:
	if not compact:
		return
	var survivors := alive_slots()
	_alive.fill(false)
	for k in survivors.size():
		if k < _alive.size():
			_alive[k] = true


func _prune() -> void:
	var cutoff := _leader_t - HISTORY_MAX_S
	while not _hist_t.is_empty() and _hist_t[0] < cutoff:
		_hist_t.remove_at(0)
		_hist_pos.remove_at(0)
	while _hist_t.size() > HISTORY_MAX_POINTS:
		_hist_t.remove_at(0)
		_hist_pos.remove_at(0)


func _sample(t: float) -> Vector2:
	var n := _hist_t.size()
	if n == 0:
		return _leader
	if t <= _hist_t[0]:
		return _hist_pos[0]
	if t >= _hist_t[n - 1]:
		return _hist_pos[n - 1]
	for k in range(1, n):
		if _hist_t[k] >= t:
			var t0 := _hist_t[k - 1]
			var t1 := _hist_t[k]
			var f := 0.0 if t1 == t0 else clampf((t - t0) / (t1 - t0), 0.0, 1.0)
			return _hist_pos[k - 1].lerp(_hist_pos[k], f)
	return _hist_pos[n - 1]
