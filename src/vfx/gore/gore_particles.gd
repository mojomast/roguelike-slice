class_name GoreParticles
extends Node2D
## Pooled CPU blood store for the gore system. Droplets and gibs live in packed
## arrays and draw through one MultiMeshInstance2D (a single draw call per
## frame). Budgets are hard caps: 1500 droplets and 48 gibs at full intensity,
## scaled by GoreSystem.scale(). When a budget is full the oldest entry dies
## first, so a burst can never grow the pool.
##
## Purely cosmetic: its own RandomNumberGenerator, never the gameplay RNG.

const MAX_PARTICLES := 1500
const MAX_GIB_CAP := 48
const CAPACITY := MAX_PARTICLES + MAX_GIB_CAP

const BLOOD_GRAVITY := 520.0
const GIB_GRAVITY := 760.0
const BLOOD_DRAG := 0.6
const GIB_DRAG := 0.2

const DEFAULT_SPEED := Vector2(60.0, 260.0)
const DEFAULT_LIFE := Vector2(0.2, 0.55)
const DEFAULT_SIZE := Vector2(1.5, 4.0)
const GIB_SPEED := Vector2(90.0, 320.0)
const GIB_LIFE := Vector2(0.45, 1.1)
const GIB_SIZE := Vector2(3.0, 6.5)
const GIB_SPIN := Vector2(-9.0, 9.0)

var _rng := RandomNumberGenerator.new()

var _p_pos := PackedVector2Array()
var _p_vel := PackedVector2Array()
var _p_life := PackedFloat32Array()
var _p_max_life := PackedFloat32Array()
var _p_size := PackedFloat32Array()
var _p_color := PackedColorArray()

var _g_pos := PackedVector2Array()
var _g_vel := PackedVector2Array()
var _g_rot := PackedFloat32Array()
var _g_spin := PackedFloat32Array()
var _g_life := PackedFloat32Array()
var _g_max_life := PackedFloat32Array()
var _g_size := PackedFloat32Array()
var _g_color := PackedColorArray()

var _mmi: MultiMeshInstance2D
var _mm: MultiMesh
var _buffer := PackedFloat32Array()


func _ready() -> void:
	z_index = 24
	_rng.seed = 0x60B1D
	_ensure_render()


func _process(delta: float) -> void:
	advance(minf(delta, 0.05))


func particle_budget() -> int:
	return int(floor(float(MAX_PARTICLES) * GoreSystem.scale()))


func gib_budget() -> int:
	return int(floor(float(MAX_GIB_CAP) * GoreSystem.scale()))


func live_particles() -> int:
	return _p_pos.size()


func live_gibs() -> int:
	return _g_pos.size()


func live_count() -> int:
	return _p_pos.size() + _g_pos.size()


func clear() -> void:
	_p_pos.clear()
	_p_vel.clear()
	_p_life.clear()
	_p_max_life.clear()
	_p_size.clear()
	_p_color.clear()
	_g_pos.clear()
	_g_vel.clear()
	_g_rot.clear()
	_g_spin.clear()
	_g_life.clear()
	_g_max_life.clear()
	_g_size.clear()
	_g_color.clear()
	if _mm != null:
		_mm.visible_instance_count = 0


## Spawns `count` blood droplets. `direction` is the spray axis; `spread` is
## the full fan width in radians (TAU = all around).
func spawn_blood(at: Vector2, direction: Vector2, count: int, color: Color,
		speed: Vector2 = DEFAULT_SPEED, life: Vector2 = DEFAULT_LIFE,
		size: Vector2 = DEFAULT_SIZE, spread: float = TAU) -> int:
	if count <= 0:
		return 0
	_ensure_render()
	var budget := particle_budget()
	if budget <= 0:
		return 0
	var axis := direction.angle() if direction.length_squared() > 0.0001 else 0.0
	var spawned := 0
	for i in count:
		if _p_pos.size() >= budget:
			_remove_oldest_particle()
		var angle := _rng.randf_range(0.0, TAU) if spread >= TAU \
			else axis + _rng.randf_range(-spread * 0.5, spread * 0.5)
		var spd := _rng.randf_range(speed.x, speed.y)
		var span := maxf(life.x, 0.01) + _rng.randf_range(0.0, maxf(life.y - life.x, 0.0))
		var s := _rng.randf_range(size.x, size.y)
		_p_pos.append(at + Vector2(_rng.randf_range(-2.0, 2.0), _rng.randf_range(-2.0, 2.0)))
		_p_vel.append(Vector2.RIGHT.rotated(angle) * spd)
		_p_life.append(span)
		_p_max_life.append(span)
		_p_size.append(s)
		_p_color.append(_shade(color))
		spawned += 1
	return spawned


## Spawns `count` tumbling gib chunks around `at`.
func spawn_gibs(at: Vector2, count: int, color: Color,
		speed: Vector2 = GIB_SPEED, life: Vector2 = GIB_LIFE,
		size: Vector2 = GIB_SIZE) -> int:
	if count <= 0:
		return 0
	_ensure_render()
	var budget := gib_budget()
	if budget <= 0:
		return 0
	var spawned := 0
	for i in count:
		if _g_pos.size() >= budget:
			_remove_oldest_gib()
		var angle := _rng.randf_range(0.0, TAU)
		var spd := _rng.randf_range(speed.x, speed.y)
		var span := _rng.randf_range(life.x, maxf(life.x, life.y))
		_g_pos.append(at)
		_g_vel.append(Vector2.RIGHT.rotated(angle) * spd)
		_g_rot.append(_rng.randf_range(0.0, TAU))
		_g_spin.append(_rng.randf_range(GIB_SPIN.x, GIB_SPIN.y))
		_g_life.append(span)
		_g_max_life.append(span)
		_g_size.append(_rng.randf_range(size.x, size.y))
		_g_color.append(_shade(color))
		spawned += 1
	return spawned


func advance(dt: float) -> void:
	if dt <= 0.0:
		return
	_cull_to_budget()
	_step_particles(dt)
	_step_gibs(dt)
	_write_buffer()


## Keeps a live pool inside the current scale's cap even after the player
## lowers gore_intensity mid-run.
func _cull_to_budget() -> void:
	var pbudget := particle_budget()
	while _p_pos.size() > pbudget:
		_remove_oldest_particle()
	var gbudget := gib_budget()
	while _g_pos.size() > gbudget:
		_remove_oldest_gib()


func _step_particles(dt: float) -> void:
	var w := 0
	for r in _p_pos.size():
		var remaining := _p_life[r] - dt
		if remaining <= 0.0:
			continue
		var v := _p_vel[r]
		v.y += BLOOD_GRAVITY * dt
		v *= maxf(0.0, 1.0 - BLOOD_DRAG * dt)
		var p := _p_pos[r] + v * dt
		if w != r:
			_p_pos[w] = p
			_p_vel[w] = v
			_p_life[w] = remaining
			_p_max_life[w] = _p_max_life[r]
			_p_size[w] = _p_size[r]
			_p_color[w] = _p_color[r]
		else:
			_p_pos[r] = p
			_p_vel[r] = v
			_p_life[r] = remaining
		w += 1
	if w != _p_pos.size():
		_resize_particles(w)


func _step_gibs(dt: float) -> void:
	var w := 0
	for r in _g_pos.size():
		var remaining := _g_life[r] - dt
		if remaining <= 0.0:
			continue
		var v := _g_vel[r]
		v.y += GIB_GRAVITY * dt
		v *= maxf(0.0, 1.0 - GIB_DRAG * dt)
		var p := _g_pos[r] + v * dt
		var rot := _g_rot[r] + _g_spin[r] * dt
		if w != r:
			_g_pos[w] = p
			_g_vel[w] = v
			_g_rot[w] = rot
			_g_spin[w] = _g_spin[r]
			_g_life[w] = remaining
			_g_max_life[w] = _g_max_life[r]
			_g_size[w] = _g_size[r]
			_g_color[w] = _g_color[r]
		else:
			_g_pos[r] = p
			_g_vel[r] = v
			_g_rot[r] = rot
			_g_life[r] = remaining
		w += 1
	if w != _g_pos.size():
		_resize_gibs(w)


func _resize_particles(count: int) -> void:
	_p_pos.resize(count)
	_p_vel.resize(count)
	_p_life.resize(count)
	_p_max_life.resize(count)
	_p_size.resize(count)
	_p_color.resize(count)


func _resize_gibs(count: int) -> void:
	_g_pos.resize(count)
	_g_vel.resize(count)
	_g_rot.resize(count)
	_g_spin.resize(count)
	_g_life.resize(count)
	_g_max_life.resize(count)
	_g_size.resize(count)
	_g_color.resize(count)


## Swap the newest entry into slot 0 so the rest keep oldest-first order.
func _remove_oldest_particle() -> void:
	var last := _p_pos.size() - 1
	if last < 0:
		return
	if last > 0:
		_p_pos[0] = _p_pos[last]
		_p_vel[0] = _p_vel[last]
		_p_life[0] = _p_life[last]
		_p_max_life[0] = _p_max_life[last]
		_p_size[0] = _p_size[last]
		_p_color[0] = _p_color[last]
	_resize_particles(last)


func _remove_oldest_gib() -> void:
	var last := _g_pos.size() - 1
	if last < 0:
		return
	if last > 0:
		_g_pos[0] = _g_pos[last]
		_g_vel[0] = _g_vel[last]
		_g_rot[0] = _g_rot[last]
		_g_spin[0] = _g_spin[last]
		_g_life[0] = _g_life[last]
		_g_max_life[0] = _g_max_life[last]
		_g_size[0] = _g_size[last]
		_g_color[0] = _g_color[last]
	_resize_gibs(last)


func _shade(base: Color) -> Color:
	var k := _rng.randf_range(0.78, 1.15)
	return Color(base.r * k, base.g * k, base.b * k, base.a)


func _ensure_render() -> void:
	if _mmi != null:
		return
	_mmi = MultiMeshInstance2D.new()
	_mmi.name = "BloodBatch"
	_mm = MultiMesh.new()
	_mm.transform_format = MultiMesh.TRANSFORM_2D
	_mm.use_colors = true
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	_mm.mesh = quad
	_mm.instance_count = CAPACITY
	_mm.visible_instance_count = 0
	_mmi.multimesh = _mm
	_mmi.texture = VfxTextures.get_texture("soft")
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_MIX
	_mmi.material = mat
	add_child(_mmi)
	_buffer.resize(CAPACITY * 12)


func _write_buffer() -> void:
	if _mm == null:
		return
	var index := 0
	for i in _p_pos.size():
		var ratio := clampf(_p_life[i] / maxf(_p_max_life[i], 0.0001), 0.0, 1.0)
		var v := _p_vel[i]
		var angle := v.angle() if v.length_squared() > 0.0001 else 0.0
		var stretch := 1.0 + minf(v.length() * 0.004, 1.4)
		var s := _p_size[i]
		var tint := _p_color[i]
		tint.a *= pow(ratio, 0.7)
		_write_instance(index, Transform2D(angle, Vector2(s * stretch, s), 0.0, _p_pos[i]), tint)
		index += 1
	for i in _g_pos.size():
		var ratio := clampf(_g_life[i] / maxf(_g_max_life[i], 0.0001), 0.0, 1.0)
		var s := _g_size[i]
		var tint := _g_color[i]
		tint.a *= pow(ratio, 0.8)
		_write_instance(index, Transform2D(_g_rot[i], Vector2(s, s), 0.0, _g_pos[i]), tint)
		index += 1
	_mm.visible_instance_count = index
	_mm.buffer = _buffer


func _write_instance(index: int, transform: Transform2D, color: Color) -> void:
	var o := index * 12
	_buffer[o] = transform.x.x
	_buffer[o + 1] = transform.y.x
	_buffer[o + 2] = 0.0
	_buffer[o + 3] = transform.origin.x
	_buffer[o + 4] = transform.x.y
	_buffer[o + 5] = transform.y.y
	_buffer[o + 6] = 0.0
	_buffer[o + 7] = transform.origin.y
	_buffer[o + 8] = color.r
	_buffer[o + 9] = color.g
	_buffer[o + 10] = color.b
	_buffer[o + 11] = color.a
