class_name TypingFlight
extends Node2D
## Render-only flight director. The physics dock stays at the centre of the
## deflect circle; the camera tracks the engagement and the ship turns to fire.

const ORIGIN := TypingView.CENTER
const RING := GlyphShotField.DEFLECT_RADIUS
const SHOT_TIME := 0.16
const BURST_TIME := 0.36

var aim := Vector2.ZERO
var pan := Vector2.ZERO
var shot_left := 0.0
var burst_left := 0.0
var error_left := 0.0
var deflect_left := 0.0
var _impact := Vector2.ZERO
var _burst := Vector2.ZERO
var _sprite: SkinnedSprite
var _calm := false
var _locked := false
var _show_ring := false
var _heading := 0.0


## Long approaches start outside the camera. Compress only the outer flight
## path, not the last 150px: the lit ring is the exact input window. Apply
## the same map to carriers, labels, beams, glyphs and their impact points.
static func project(at: Vector2) -> Vector2:
	var delta := at - ORIGIN
	var distance := delta.length()
	if distance <= RING:
		return at
	var dir := delta / distance
	var edge := minf(393.0 / maxf(absf(dir.x), 0.01), 183.0 / maxf(absf(dir.y), 0.01))
	var start := minf(700.0 / maxf(absf(dir.x), 0.01), 420.0 / maxf(absf(dir.y), 0.01))
	return ORIGIN + dir * remap(minf(distance, start), RING, start, RING, edge)


func reset() -> void:
	_park_ship()
	shot_left = 0.0
	burst_left = 0.0
	visible = false


## Parks the ship at the dock. The shot that closed a phase keeps drawing
## until its timers run out; reset() is the full clear used by a new segment.
func release() -> void:
	_park_ship()


func showing_discharge() -> bool:
	return shot_left > 0.0 or burst_left > 0.0


func linger(dt: float) -> void:
	if not showing_discharge():
		return
	shot_left = maxf(0.0, shot_left - dt)
	burst_left = maxf(0.0, burst_left - dt)
	if showing_discharge():
		queue_redraw()


func _park_ship() -> void:
	if is_instance_valid(_sprite):
		_sprite.rotation = 0.0
		_sprite.position = Vector2.ZERO
	_sprite = null
	_heading = 0.0
	aim = Vector2.ZERO
	pan = Vector2.ZERO
	error_left = 0.0
	deflect_left = 0.0
	_locked = false
	_show_ring = false


func fire(at: Vector2, final: bool) -> void:
	_impact = project(at)
	shot_left = SHOT_TIME
	error_left = 0.0
	if final:
		_burst = _impact
		burst_left = BURST_TIME


func deflect(_id: int, _letter: String, at: Vector2) -> void:
	deflect_left = 0.28
	_burst = at
	burst_left = BURST_TIME


func follow(dt: float, sprite: SkinnedSprite, target: TypingCarrier, locked: bool,
		has_shots: bool, reduced: bool) -> void:
	_sprite = sprite
	visible = true
	_calm = reduced
	_locked = locked
	_show_ring = has_shots
	shot_left = maxf(0.0, shot_left - dt)
	burst_left = maxf(0.0, burst_left - dt)
	error_left = maxf(0.0, error_left - dt)
	deflect_left = maxf(0.0, deflect_left - dt)
	aim = project(target.global_position) - ORIGIN if target != null else Vector2.ZERO
	var direction := (_impact - ORIGIN) if shot_left > 0.0 else aim
	# Lead into a lock without panning beyond the overscan of the 1.25x zoom.
	var lead := direction.normalized() * Vector2(86, 31)
	pan = Vector2.ZERO if reduced else pan.lerp(lead, 1.0 - exp(-dt * 4.0))
	_heading = rotate_toward(_heading, direction.angle(), dt * 12.0)
	sprite.rotation = 0.0 if reduced else _heading
	var recoil := 9.0 * shot_left / SHOT_TIME
	sprite.position = Vector2.ZERO if reduced else -direction.normalized() * recoil
	queue_redraw()


func _draw() -> void:
	var color := Palette.DANGER if error_left > 0.0 else Palette.PLAYER_ACCENT
	if _show_ring or deflect_left > 0.0:
		var ring_color := Palette.GOLD if deflect_left > 0.0 else Palette.SHIELD
		draw_arc(ORIGIN, RING, 0, TAU, 80, Color(ring_color, 0.52), 1.6, true)
		for i in 12:
			var ray := Vector2.from_angle(TAU * i / 12.0)
			draw_line(ORIGIN + ray * (RING - 6), ORIGIN + ray * RING, ring_color, 2.0)
	if aim.length() > 48.0:
		var end := ORIGIN + aim
		var ray := aim.normalized()
		draw_dashed_line(ORIGIN + ray * 33, end - ray * 22, Color(color, 0.55), 1.5, 7.0)
		for i in 4:
			var angle := i * PI * 0.5 - 0.36
			draw_arc(end, 24, angle, angle + 0.72, 8, color, 3.0 if _locked else 1.5, true)
	if shot_left > 0.0:
		var origin := ORIGIN + ORIGIN.direction_to(_impact) * 27.0
		var fade := shot_left / SHOT_TIME
		draw_line(origin, _impact, Color(color, fade * 0.45), 7.0, true)
		draw_line(origin, _impact, Color(Color.WHITE, fade), 2.0, true)
		draw_circle(_impact, 7 * fade, color)
	if burst_left > 0.0:
		var fade := burst_left / BURST_TIME
		var radius := 26.0 if _calm else lerpf(54, 14, fade)
		draw_arc(_burst, radius, 0, TAU, 32, Color(Palette.GOLD, fade), 2, true)
		if not _calm:
			for i in 8:
				var ray := Vector2.from_angle(i * PI / 4)
				draw_line(_burst + ray * radius, _burst + ray * (radius + 16 * fade),
					Color(Palette.GOLD, fade), 2.5, true)
