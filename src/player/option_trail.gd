class_name OptionTrail
extends Node2D
## Gradius options. "trail" mode: each option sits at a fixed delay along a
## history of ship positions that only records while the ship moves, so
## options never collapse onto a parked ship. "orbit" mode (an upgrade):
## options circle the ship. Options with the "options_block" rule erase
## enemy bullets they touch.

const SPACING := 14
const HISTORY := 128
const ORBIT_RADIUS := 56.0
const BLOCK_RADIUS := 14.0

var count := 0
var mode := "trail"
var options: Array[SkinnedSprite] = []
var _history := PackedVector2Array()
var _head := 0
var _filled := 0
var _orbit_angle := 0.0
var _trails: Array[int] = []


func _ready() -> void:
	top_level = true
	z_index = 22
	_history.resize(HISTORY)


func reset(at: Vector2) -> void:
	_history.resize(HISTORY)
	for i in HISTORY:
		_history[i] = at
	_head = 0
	_filled = HISTORY


func set_count(n: int) -> void:
	while options.size() < n:
		var s := SkinnedSprite.new()
		s.asset_key = "option"
		s.size = Vector2(22, 22)
		add_child(s)
		options.append(s)
		_trails.append(VFX.attach(&"option_glow", s))
	while options.size() > n:
		var s: SkinnedSprite = options.pop_back()
		VFX.stop(_trails.pop_back())
		EventBus.vfx_requested.emit(&"option_lost", s.global_position, 0.0)
		s.queue_free()
	count = n


func record(ship_pos: Vector2, moved: bool) -> void:
	if moved or _filled == 0:
		_head = (_head + 1) % HISTORY
		_history[_head] = ship_pos
		_filled = mini(_filled + 1, HISTORY)


func update(dt: float, world: WorldContext, ship_pos: Vector2) -> void:
	_orbit_angle += dt * 3.2
	for i in options.size():
		options[i].global_position = option_position(i, ship_pos)
	if world.rules.b("options_block") and world.bullets:
		for o in options:
			var cancelled := world.bullets.cancel_in_radius(BulletField.Team.ENEMY, o.global_position, BLOCK_RADIUS)
			for at in cancelled:
				VFX.play(&"armor_spark", at)


func option_position(i: int, ship_pos: Vector2) -> Vector2:
	if mode == "orbit":
		var a := _orbit_angle + TAU * i / maxf(1.0, count)
		return ship_pos + Vector2.from_angle(a) * ORBIT_RADIUS
	var back := mini((i + 1) * SPACING, _filled - 1)
	return _history[posmod(_head - back, HISTORY)]


func positions() -> Array[Vector2]:
	var out: Array[Vector2] = []
	for o in options:
		out.append(o.global_position)
	return out


func _exit_tree() -> void:
	for h in _trails:
		VFX.stop(h)
