class_name BalletAccents
extends Node2D
## One bounded pool in the HUD canvas, behind its readouts. Sample across a
## whole cancellation, not just the first corner scanned by the bullet field.

const CAP := 96
const PER_SHOWER := 32
const LIFE := 0.36
const SPOT_TIME := 0.82
enum Surface { HULL, SHIELD, SOFT }

var _origin := PackedVector2Array()
var _speed := PackedVector2Array()
var _tint := PackedColorArray()
var _life := PackedFloat32Array()
var _cursor := 0
var _impact_gap := 0.0
var live := 0
var spot_time := 0.0
var spot_at := Vector2.ZERO
var incoming := Vector2.ZERO


func _ready() -> void:
	_origin.resize(CAP)
	_speed.resize(CAP)
	_tint.resize(CAP)
	_life.resize(CAP)
	EventBus.run_started.connect(func(_seed: int) -> void:
		_clear()
		spot_time = 0.0
		queue_redraw())
	EventBus.death_spotlight.connect(_spotlight)
	EventBus.player_respawned.connect(func(_at: Vector2) -> void:
		spot_time = 0.0
		queue_redraw())
	EventBus.ballet_cancelled.connect(_shower)
	EventBus.enemy_damaged.connect(_impact)
	EventBus.fusion_ignited.connect(func(_id: StringName, at: Vector2) -> void:
		burst(at, Palette.PLAYER_ACCENT, 18))
	EventBus.power_activated.connect(func(_id: StringName, _level: int, at: Vector2) -> void:
		burst(at, Palette.PLAYER, 10))
	EventBus.boss_defeated.connect(func(_title: String, at: Vector2) -> void:
		burst(at, Palette.GOLD, 36))
	EventBus.overdrive_finished.connect(func(at: Vector2, count: int, _kind: StringName) -> void:
		burst(at, Palette.GOLD, clampi(count, 12, 32)))


func _clear() -> void:
	live = 0
	_life.fill(0.0)
	_impact_gap = 0.0


func _spotlight(at: Vector2, velocity: Vector2, _cause: StringName) -> void:
	_clear()
	spot_at = at
	incoming = velocity.normalized()
	spot_time = SPOT_TIME
	queue_redraw()


static func surface(id: StringName) -> Surface:
	match id:
		&"shieldbearer", &"sentinel", &"mirror_tutor", &"mirror_tutor_elite", &"orbiter":
			return Surface.SHIELD
		&"leech", &"clotter", &"parasite", &"jelly_blob", &"vein_crawler", &"vein_crawler_heavy", \
		&"macrophage", &"neutrophil", &"brood_pod", &"bile_spitter", &"nerve_spitter", &"sinew_whip":
			return Surface.SOFT
	return Surface.HULL


func _impact(id: StringName, at: Vector2) -> void:
	if _impact_gap > 0.0:
		return
	_impact_gap = 0.08
	match surface(id):
		Surface.SHIELD:
			burst(at, Palette.SHIELD, 6, 95.0)
		Surface.SOFT:
			burst(at, Palette.ENEMY_ALT, 4, 46.0)
		_:
			burst(at, Palette.GOLD, 3, 145.0)


func _shower(points: PackedVector2Array, _value: int) -> void:
	if Settings.reduced_motion():
		return
	var samples := mini(PER_SHOWER, points.size())
	for i in samples:
		var index := floori(float(i) * (points.size() - 1) / maxi(1, samples - 1))
		var at := points[index]
		var side := sin(float(i) * 2.4) * 70.0
		_add(at, Vector2(side, -96.0), Palette.GOLD)
		_add(at, Vector2(-side, -56.0), Palette.PLAYER)


func burst(at: Vector2, tint: Color, count: int, speed: float = 210.0) -> void:
	if Settings.reduced_motion():
		return
	for i in mini(count, CAP):
		var dir := Vector2.from_angle(TAU * float(i) / count)
		_add(at + dir * 6.0, dir * speed * (1.0 if i % 2 == 0 else 0.65), tint)


func _add(at: Vector2, velocity: Vector2, tint: Color) -> void:
	if _life[_cursor] <= 0.0:
		live += 1
	_origin[_cursor] = at
	_speed[_cursor] = velocity
	_tint[_cursor] = tint
	_life[_cursor] = LIFE
	_cursor = (_cursor + 1) % CAP


func _process(delta: float) -> void:
	_impact_gap = maxf(0.0, _impact_gap - delta)
	if live == 0 and spot_time <= 0.0:
		return
	spot_time = maxf(0.0, spot_time - delta)
	if Settings.reduced_motion():
		_clear()
	else:
		for i in CAP:
			if _life[i] > 0.0:
				_life[i] -= delta
				if _life[i] <= 0.0:
					live -= 1
	queue_redraw()


func _draw() -> void:
	if live > 0:
		for i in CAP:
			if _life[i] <= 0.0:
				continue
			var age := LIFE - _life[i]
			var pos := _origin[i] + _speed[i] * age + Vector2.DOWN * (age * age * 135.0)
			draw_line(pos, pos - _speed[i] * 0.045, Color(_tint[i], 0.8 * _life[i] / LIFE), 1.8)
	if spot_time > 0.0:
		var alpha := minf(0.85, spot_time * 3.0)
		var ink := Color(Palette.GOLD, alpha)
		var radius := 32.0 if Settings.reduced_motion() else 32.0 + 14.0 * spot_time / SPOT_TIME
		for i in 4:
			var angle := i * PI * 0.5
			draw_arc(spot_at, radius, angle - 0.46, angle + 0.46, 12, ink, 2.0)
		if incoming != Vector2.ZERO:
			var tip := spot_at - incoming * 11.0
			draw_line(spot_at - incoming * 78.0, tip, ink, 2.0)
			for offset in [-0.5, 0.5]:
				draw_line(tip, tip - incoming.rotated(offset) * 12.0, ink, 2.0)
