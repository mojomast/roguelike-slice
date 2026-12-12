class_name OptionTrail
extends Node2D
## Gradius options. "trail" mode: each option sits at a fixed delay along a
## history of ship positions that only records while the ship moves, so
## options never collapse onto a parked ship. "orbit" mode (an upgrade):
## options circle the ship. The newer option_formation rule can also pin
## them above and below the ship, fan them ahead of it, or make them seek the
## nearest enemy on a leash before easing back to the trail. Options with the
## "options_block" rule erase enemy bullets they touch.

const SPACING := 14
const HISTORY := 128
const ORBIT_RADIUS := 56.0
const BLOCK_RADIUS := 14.0
const FIXED_VERTICAL_STEP := 34.0
const SPREAD_RADIUS := 56.0
const FORMATION_BLEND_TIME := 0.25
const FORMATION_HOLD_TIME := 0.5
const FORMATION_ORDER: Array[String] = ["trail", "orbit", "fixed", "spread"]
const SEEK_FORMATION := "seek"
const SEEK_RADIUS := 260.0
const SEEK_STANDOFF := 90.0
const SEEK_LEASH := 220.0
const SEEK_SPEED := 340.0
const SEEK_RETURN_SPEED := 240.0

@export var spread_angle_step := PI / 10.0

var count := 0
var mode := "trail"
## Empty until the first update, so direct legacy uses of mode keep their
## old behaviour without needing a WorldContext.
var formation := ""
var can_cycle := true
var hold_time := 0.0
var options: Array[SkinnedSprite] = []
var _history := PackedVector2Array()
var _head := 0
var _filled := 0
var _orbit_angle := 0.0
var _trails: Array[int] = []
var _base_initialized := false
var _base_formation := ""
var _cycled_this_hold := false
var _last_ship_pos := Vector2.ZERO
var _blend_timer := FORMATION_BLEND_TIME
var _blend_from: Array[Vector2] = []
var _seek_positions: Array[Vector2] = []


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
	_last_ship_pos = at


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
	_last_ship_pos = ship_pos
	_sync_formation_rule(world)
	_update_formation_hold(dt)
	if _blend_timer < FORMATION_BLEND_TIME:
		_blend_timer = minf(_blend_timer + dt, FORMATION_BLEND_TIME)
		if _blend_timer >= FORMATION_BLEND_TIME:
			_blend_from.clear()
	_orbit_angle += dt * 3.2
	if _active_formation() == SEEK_FORMATION:
		_update_seek(dt, world, ship_pos)
	for i in options.size():
		options[i].global_position = option_position(i, ship_pos)
	if world != null and world.rules != null and world.rules.b("options_block") and world.bullets:
		for o in options:
			var cancelled := world.bullets.cancel_in_radius(BulletField.Team.ENEMY, o.global_position, BLOCK_RADIUS)
			for at in cancelled:
				VFX.play(&"armor_spark", at)


func cycle_formation() -> void:
	var index := FORMATION_ORDER.find(_active_formation())
	_set_formation(FORMATION_ORDER[(index + 1) % FORMATION_ORDER.size()])


## Radians for each option's outgoing shot, with 0 pointing right. Only the
## spread formation angles fire; other formations keep the classic rightward shot.
func option_angles() -> Array[float]:
	var out: Array[float] = []
	var spread := _active_formation() == "spread"
	for i in options.size():
		out.append(_spread_angle(i) if spread else 0.0)
	return out


func option_position(i: int, ship_pos: Vector2) -> Vector2:
	var target := _formation_position(i, ship_pos, _active_formation())
	if _blend_timer < FORMATION_BLEND_TIME and i < _blend_from.size():
		var weight := clampf(_blend_timer / FORMATION_BLEND_TIME, 0.0, 1.0)
		return _blend_from[i].lerp(target, weight)
	return target


func positions() -> Array[Vector2]:
	var out: Array[Vector2] = []
	for o in options:
		out.append(o.global_position)
	return out


func _sync_formation_rule(world: WorldContext) -> void:
	var base := _valid_formation(mode)
	var rule := ""
	if world != null and world.rules != null:
		rule = String(world.rules.values.get("option_formation", "")).strip_edges()
	if rule != "":
		base = _valid_formation(rule)
	if not _base_initialized:
		_base_initialized = true
		_base_formation = base
		if formation == "":
			formation = base
		return
	if base != _base_formation:
		_base_formation = base
		_set_formation(base)


func _update_formation_hold(dt: float) -> void:
	var pressed := can_cycle and InputMap.has_action("power") and Input.is_action_pressed("power")
	if pressed:
		hold_time += dt
		if hold_time > FORMATION_HOLD_TIME and not _cycled_this_hold:
			cycle_formation()
			_cycled_this_hold = true
	else:
		hold_time = 0.0
		_cycled_this_hold = false


func _set_formation(p_next: String) -> void:
	var next := _valid_formation(p_next)
	if next == _active_formation():
		return
	_capture_positions()
	formation = next
	if next == SEEK_FORMATION:
		_seek_positions.clear()


func _capture_positions() -> void:
	var captured: Array[Vector2] = []
	for i in options.size():
		captured.append(option_position(i, _last_ship_pos))
	_blend_from = captured
	_blend_timer = 0.0 if not _blend_from.is_empty() else FORMATION_BLEND_TIME


func _active_formation() -> String:
	var value := formation if formation != "" else mode
	return _valid_formation(value)


func _valid_formation(value: String) -> String:
	if value == SEEK_FORMATION:
		return SEEK_FORMATION
	return value if FORMATION_ORDER.has(value) else "trail"


func _formation_position(i: int, ship_pos: Vector2, which: String) -> Vector2:
	match which:
		"orbit":
			var a := _orbit_angle + TAU * i / maxf(1.0, count)
			return ship_pos + Vector2.from_angle(a) * ORBIT_RADIUS
		"fixed":
			var tier := int(floor(float(i) * 0.5)) + 1
			var side := -1.0 if i % 2 == 0 else 1.0
			return ship_pos + Vector2(0.0, side * FIXED_VERTICAL_STEP * float(tier))
		"spread":
			return ship_pos + Vector2.from_angle(_spread_angle(i)) * SPREAD_RADIUS
		"seek":
			return _seek_positions[i] if i < _seek_positions.size() else _trail_position(i)
		_:
			return _trail_position(i)


func _trail_position(i: int) -> Vector2:
	var back := mini((i + 1) * SPACING, _filled - 1)
	return _history[posmod(_head - back, HISTORY)]


func _update_seek(dt: float, world: WorldContext, ship_pos: Vector2) -> void:
	_ensure_seek_positions()
	for i in _seek_positions.size():
		var current := _seek_positions[i]
		var desired := _trail_position(i)
		var speed := SEEK_RETURN_SPEED
		var target := _nearest_enemy(current, world)
		if target != null:
			var away := current - target.global_position
			if away.length_squared() < 0.0001:
				away = ship_pos - target.global_position
			if away.length_squared() < 0.0001:
				away = Vector2.LEFT
			desired = target.global_position + away.normalized() * SEEK_STANDOFF
			var offset := desired - ship_pos
			if offset.length() > SEEK_LEASH:
				desired = ship_pos + offset.normalized() * SEEK_LEASH
			speed = SEEK_SPEED
		_seek_positions[i] = current.move_toward(desired, speed * dt)


func _ensure_seek_positions() -> void:
	if _seek_positions.size() == options.size():
		return
	_seek_positions.clear()
	for i in options.size():
		_seek_positions.append(_trail_position(i))


func _nearest_enemy(from: Vector2, world: WorldContext) -> Entity:
	if world == null:
		return null
	var best: Entity = null
	var best_distance := SEEK_RADIUS * SEEK_RADIUS
	for e in world.enemies:
		if e == null or not is_instance_valid(e) or e.dead:
			continue
		var distance := from.distance_squared_to(e.global_position)
		if distance <= best_distance:
			best_distance = distance
			best = e
	return best


func _spread_angle(i: int) -> float:
	return (float(i) - float(maxi(count - 1, 0)) * 0.5) * spread_angle_step


func _exit_tree() -> void:
	for h in _trails:
		VFX.stop(h)
