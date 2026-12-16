class_name GoreDrips
extends Node2D
## GORE-2: slow blood drops that form on the ceiling, stretch, fall under
## gravity and splash a few droplets when they hit the bottom.
##
## At full intensity five drops form per second; the rate and splash
## count scale with `GoreSystem.scale()`. Splashes are fed to
## `GoreSystem.particles`, so they show up in the F9 particle total. Purely
## visual: owns a cosmetic RNG only.

const BLOOD_ROLE := &"blood"
const BLOOD_BASE := Color(0.58, 0.045, 0.055, 1.0)

const DROPS_PER_SECOND := 5.0
const MAX_DROPS := 24
const FORM_TIME := Vector2(0.5, 1.2)
const DROP_GRAVITY := 780.0
const DROP_START_SPEED := 20.0
const WIDTH := Vector2(2.0, 4.0)
const FORM_LENGTH := Vector2(10.0, 64.0)
const STRETCH_PER_SPEED := 0.08
const MAX_STRETCH := 2.5

const SPLASH_DROPLETS := 7
const SPLASH_SPEED := Vector2(40.0, 170.0)
const SPLASH_LIFE := Vector2(0.18, 0.42)
const SPLASH_SIZE := Vector2(1.2, 2.8)
const SPLASH_SPREAD := 2.2

const TOP_Y := -8.0
const BOTTOM_MARGIN := 18.0
const RNG_SEED := 0xD21F5

const STATE_FORMING := 0
const STATE_FALLING := 1

var _rng := RandomNumberGenerator.new()
var _state := PackedByteArray()
var _x := PackedFloat32Array()
var _y := PackedFloat32Array()
var _vy := PackedFloat32Array()
var _age := PackedFloat32Array()
var _form := PackedFloat32Array()
var _width := PackedFloat32Array()
var _length := PackedFloat32Array()

var _spawn_accum := 0.0
var _splashes := 0
var _drip_tex: Array[Texture2D] = []
var _wall: Array[Texture2D] = []


func _ready() -> void:
	z_index = 25
	_rng.seed = RNG_SEED
	for key: String in ["splat_1", "splat_3", "blood_pool", "gib_2", "gib_4"]:
		_wall.append(SkinLibrary.blood_texture(key))
	for key: String in ["drip_1", "drip_2"]:
		var tex := SkinLibrary.blood_texture(key)
		if tex != null:
			_drip_tex.append(tex)
	EventBus.level_changed.connect(_on_level_changed)


func _process(delta: float) -> void:
	advance(minf(delta, 0.05))


func live_count() -> int:
	return _x.size()


func splash_count() -> int:
	return _splashes


func drop_y(index: int) -> float:
	if index < 0 or index >= _y.size():
		return 0.0
	return _y[index]


func drop_x(index: int) -> float:
	if index < 0 or index >= _x.size():
		return 0.0
	return _x[index]


func clear() -> void:
	_state.clear()
	_x.clear()
	_y.clear()
	_vy.clear()
	_age.clear()
	_form.clear()
	_width.clear()
	_length.clear()
	_spawn_accum = 0.0
	queue_redraw()


## Forces one drop to start forming at the ceiling. Returns the live count.
func spawn_drop() -> int:
	if not GoreSystem.active():
		return 0
	var cap := maxi(1, int(round(float(MAX_DROPS) * GoreSystem.scale())))
	while _x.size() >= cap:
		_remove_oldest()
	var view := _view_size()
	_state.append(STATE_FORMING)
	_x.append(_rng.randf_range(24.0, maxf(25.0, view.x - 24.0)))
	_y.append(TOP_Y + FORM_LENGTH.x)
	_vy.append(0.0)
	_age.append(0.0)
	_form.append(_rng.randf_range(FORM_TIME.x, FORM_TIME.y))
	_width.append(_rng.randf_range(WIDTH.x, WIDTH.y))
	_length.append(FORM_LENGTH.x)
	queue_redraw()
	return _x.size()


func advance(dt: float) -> void:
	if not GoreSystem.active():
		if not _x.is_empty():
			clear()
		return
	if dt <= 0.0:
		return
	var rate := DROPS_PER_SECOND * GoreSystem.scale()
	if Settings.reduced_motion() or AccessibilityOptions.clarity_on():
		rate *= 0.4
	_spawn_accum += rate * dt
	while _spawn_accum >= 1.0:
		_spawn_accum -= 1.0
		spawn_drop()
	var bottom := _bottom_y()
	var w := 0
	var count := _x.size()
	for r in count:
		var state := _state[r]
		var x := _x[r]
		var y := _y[r]
		var vy := _vy[r]
		var age := _age[r] + dt
		var form := _form[r]
		var length := _length[r]
		if state == STATE_FORMING:
			var k := clampf(age / maxf(form, 0.0001), 0.0, 1.0)
			length = lerpf(FORM_LENGTH.x, FORM_LENGTH.y, k)
			y = TOP_Y + length
			if k >= 1.0:
				state = STATE_FALLING
				vy = DROP_START_SPEED
		else:
			vy += DROP_GRAVITY * dt
			y += vy * dt
			length = clampf(vy * STRETCH_PER_SPEED, 28.0, FORM_LENGTH.y * MAX_STRETCH)
			if y >= bottom:
				_splash(x, bottom)
				continue
		if w != r:
			_state[w] = state
			_x[w] = x
			_y[w] = y
			_vy[w] = vy
			_age[w] = age
			_form[w] = form
			_width[w] = _width[r]
			_length[w] = length
		else:
			_state[r] = state
			_y[r] = y
			_vy[r] = vy
			_age[r] = age
			_length[r] = length
		w += 1
	if w != _x.size():
		_resize(w)
	queue_redraw()


func _draw() -> void:
	if not GoreSystem.active():
		return
	_draw_wall_stains()
	var color := _blood_color()
	var tint := Color(1.0, 0.78, 0.74, 0.95)
	for i in _x.size():
		var tip := Vector2(_x[i], _y[i])
		var length := maxf(_length[i], 18.0)
		if not _drip_tex.is_empty():
			var tex := _drip_tex[i % _drip_tex.size()]
			var w := maxf(_width[i] * 8.0, 16.0)
			draw_texture_rect(tex, Rect2(tip.x - w * 0.5, tip.y - length, w, length), false, tint)
		else:
			var tail := tip - Vector2(0.0, length)
			draw_line(tail, tip, color, _width[i], true)
			draw_circle(tip, _width[i] * 0.9, color)


## The boss backdrop is opaque. Keep the wet edges visible through its
## crossfade without spending any of the live collision-effect budget.
func _draw_wall_stains() -> void:
	var size := _view_size()
	var opacity := minf(1.0, GoreSystem.scale())
	if AccessibilityOptions.clarity_on():
		opacity *= 0.4
	var tint := Color(1.0, 0.85, 0.8, opacity)
	for i in 9:
		var x := size.x * (i + 0.5) / 9.0
		var y := 16.0 + (i * 31) % 44
		var stain := _wall[i % 2]
		if stain != null:
			draw_texture_rect(stain, Rect2(x - 120, y - 104, 240, 218), false, tint)
		if _wall[2] != null:
			draw_texture_rect(_wall[2], Rect2(x - 125, size.y - 95, 250, 120), false, tint)
		var chunk := _wall[3 + i % 2]
		if chunk != null:
			draw_texture_rect(chunk, Rect2(x - 43, size.y - 80 - y * 0.5, 86, 86), false, tint)


func _splash(x: float, y: float) -> void:
	_splashes += 1
	var gore := GoreSystem.instance()
	if gore == null or gore.particles == null:
		return
	var count := maxi(1, int(round(float(SPLASH_DROPLETS) * GoreSystem.scale())))
	gore.particles.spawn_blood(Vector2(x, y), Vector2.UP, count, _blood_color(),
		SPLASH_SPEED, SPLASH_LIFE, SPLASH_SIZE, SPLASH_SPREAD)


func _blood_color() -> Color:
	return VfxTintProfile.resolve_color_for(GoreSystem.active_tint(), BLOOD_ROLE, BLOOD_BASE)


func _view_size() -> Vector2:
	if is_inside_tree():
		return get_viewport().get_visible_rect().size
	return Vector2(1280.0, 720.0)


func _bottom_y() -> float:
	return _view_size().y - BOTTOM_MARGIN


func _remove_oldest() -> void:
	if _x.is_empty():
		return
	_state.remove_at(0)
	_x.remove_at(0)
	_y.remove_at(0)
	_vy.remove_at(0)
	_age.remove_at(0)
	_form.remove_at(0)
	_width.remove_at(0)
	_length.remove_at(0)


func _resize(count: int) -> void:
	_state.resize(count)
	_x.resize(count)
	_y.resize(count)
	_vy.resize(count)
	_age.resize(count)
	_form.resize(count)
	_width.resize(count)
	_length.resize(count)


func _on_level_changed(_level_id: StringName, _display_name: String) -> void:
	clear()
