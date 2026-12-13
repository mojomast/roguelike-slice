class_name StrafeBehavior
extends EnemyBehavior
## Slides vertically inside a lane, reversing at the lane edges, and asks to
## fire while the player sits inside a forward cone. The lane is centred on the
## first position seen and clamped to the playfield bounds.

const DEFAULT_SPEED := 80.0
const DEFAULT_LANE_WIDTH := 140.0
const DEFAULT_FIRE_CONE_DEG := 25.0
const DEFAULT_DIRECTION := 1.0
## Enemies fly left, so the fire cone looks down -X.
const FACING := Vector2.LEFT

var _speed := DEFAULT_SPEED
var _lane_width := DEFAULT_LANE_WIDTH
var _fire_cone_deg := DEFAULT_FIRE_CONE_DEG
var _direction := DEFAULT_DIRECTION
var _randomize_direction := false
var _lane_center := 0.0
var _lane_ready := false


func reset() -> void:
	_lane_ready = false
	_direction = DEFAULT_DIRECTION


func _configure() -> void:
	_speed = maxf(_num("speed", DEFAULT_SPEED), 0.0)
	_lane_width = maxf(_num("lane_width", DEFAULT_LANE_WIDTH), 0.0)
	_fire_cone_deg = clampf(_num("fire_cone_deg", DEFAULT_FIRE_CONE_DEG), 0.0, 180.0)
	_direction = clampf(_num("direction", DEFAULT_DIRECTION), -1.0, 1.0)
	if is_zero_approx(_direction):
		_direction = DEFAULT_DIRECTION
	_randomize_direction = _flag("randomize_direction", false)


func step(ctx: Dictionary, dt: float) -> Dictionary:
	var pos: Vector2 = ctx.get("pos", Vector2.ZERO)
	var player_pos: Vector2 = ctx.get("player_pos", pos)
	var bounds: Rect2 = ctx.get("bounds", Rect2())
	var rng: RandomNumberGenerator = ctx.get("rng", null)
	if not _lane_ready:
		_lane_center = pos.y
		_lane_ready = true
		if _randomize_direction and rng != null:
			_direction = 1.0 if rng.randf() < 0.5 else -1.0
	var half := _lane_width * 0.5
	var low := _lane_center - half
	var high := _lane_center + half
	if bounds.size.y > 0.0:
		low = maxf(low, bounds.position.y)
		high = minf(high, bounds.end.y)
	if low > high:
		low = _lane_center
		high = _lane_center
	var next_y := pos.y + _direction * _speed * dt
	if next_y <= low:
		next_y = low
		_direction = 1.0
	elif next_y >= high:
		next_y = high
		_direction = -1.0
	var velocity := Vector2.ZERO
	if dt > 0.0:
		velocity = Vector2(0.0, (next_y - pos.y) / dt)
	return result(velocity, _player_in_cone(pos, player_pos), false)


func _player_in_cone(pos: Vector2, player_pos: Vector2) -> bool:
	var to_player := player_pos - pos
	if to_player.length() < 1.0:
		return false
	return absf(rad_to_deg(FACING.angle_to(to_player))) <= _fire_cone_deg
