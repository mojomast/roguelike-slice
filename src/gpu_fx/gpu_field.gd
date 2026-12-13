class_name GpuField
extends Node2D
## "Neon Storm": a cosmetic particle field (ambient energy motes streaming
## past, blown outward by explosions through EventBus.field_impulse).
##
## Two backends behind one interface:
##   CPU - implemented: ~1.2k motes in packed arrays drawn with one MultiMesh.
##         Runs everywhere (Compatibility, headless tests).
##   GPU - the cloud-GPU feature: a RenderingDevice compute shader advancing
##         50k+ motes in storage buffers, drawn via Texture2DRD with no CPU
##         readback. See ARCHITECTURE.md "Cloud GPU feature" for verification.
## Purely cosmetic: it never affects gameplay or determinism.

enum Backend { CPU, GPU }

const CPU_CAPACITY := 1200
const GPU_TARGET_CAPACITY := 65536
const FIELD := Rect2(-40, -40, 1360, 800)

var backend: Backend = Backend.CPU
var gpu_capacity := GPU_TARGET_CAPACITY
var impulses_received := 0
var _compute: GpuFieldCompute
var _gpu_sprite: Sprite2D
var _pos := PackedVector2Array()
var _vel := PackedVector2Array()
var _depth := PackedFloat32Array()
var _rng := RandomNumberGenerator.new()
var _mmi: MultiMeshInstance2D
var _buffer := PackedFloat32Array()


static func gpu_supported() -> bool:
	var method := str(RenderingServer.get_current_rendering_method())
	return method in ["forward_plus", "mobile"] and RenderingServer.get_rendering_device() != null \
		and DisplayServer.get_name() != "headless"


func gpu_implemented() -> bool:
	return backend == Backend.GPU and _compute != null and _compute.is_ready()


func _ready() -> void:
	z_index = -50
	backend = Backend.CPU
	_rng.seed = 99
	if gpu_supported() and _init_gpu():
		backend = Backend.GPU
	else:
		_init_cpu()
	EventBus.field_impulse.connect(impulse)


func _exit_tree() -> void:
	if _compute != null:
		_compute.shutdown()
		_compute = null


func capacity() -> int:
	return _compute.capacity() if backend == Backend.GPU and _compute != null else CPU_CAPACITY


func live_count() -> int:
	return _compute.live_count() if backend == Backend.GPU and _compute != null else _pos.size()


func get_status() -> Dictionary:
	return {
		"backend": Backend.keys()[backend],
		"gpu_supported": gpu_supported(),
		"gpu_implemented": gpu_implemented(),
		"capacity": capacity(),
		"live": live_count(),
		"rendering_method": str(RenderingServer.get_current_rendering_method()),
	}


## Pushes motes away from `at`. strength 1 = small explosion.
func impulse(at: Vector2, strength: float, radius: float) -> void:
	impulses_received += 1
	if backend == Backend.GPU and _compute != null:
		_compute.impulse(at, strength, radius)
		return
	var r2 := radius * radius
	for i in _pos.size():
		var d := _pos[i] - at
		var l2 := d.length_squared()
		if l2 < r2 and l2 > 0.01:
			var k := (1.0 - l2 / r2) * strength * 420.0 * (0.5 + _depth[i])
			_vel[i] += d.normalized() * k


func _init_gpu() -> bool:
	_compute = GpuFieldCompute.new()
	if not _compute.initialize(maxi(50000, gpu_capacity), FIELD, Palette.PLAYER, Palette.GOLD):
		push_warning("Neon Storm compute backend failed: %s; using CPU" % _compute.initialization_error)
		_compute = null
		return false
	_gpu_sprite = Sprite2D.new()
	_gpu_sprite.centered = false
	_gpu_sprite.position = FIELD.position
	_gpu_sprite.texture = _compute.output_texture()
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_gpu_sprite.material = mat
	add_child(_gpu_sprite)
	return true


func _init_cpu() -> void:
	_pos.resize(CPU_CAPACITY)
	_vel.resize(CPU_CAPACITY)
	_depth.resize(CPU_CAPACITY)
	for i in CPU_CAPACITY:
		_pos[i] = Vector2(_rng.randf_range(FIELD.position.x, FIELD.end.x), _rng.randf_range(FIELD.position.y, FIELD.end.y))
		_depth[i] = _rng.randf()
		_vel[i] = Vector2.ZERO
	_mmi = MultiMeshInstance2D.new()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_2D
	mm.use_colors = true
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	mm.mesh = quad
	mm.instance_count = CPU_CAPACITY
	_mmi.multimesh = mm
	_mmi.texture = VfxTextures.get_texture("soft")
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_mmi.material = mat
	add_child(_mmi)
	_buffer.resize(CPU_CAPACITY * 12)


func _process(delta: float) -> void:
	advance(minf(delta, 0.05))


func advance(dt: float) -> void:
	if backend == Backend.GPU and _compute != null:
		_compute.advance(dt)
		return
	var base := -60.0
	for i in _pos.size():
		var depth := _depth[i]
		var drift := Vector2(base * (0.3 + depth * 2.2), 0)
		var v := _vel[i]
		v *= maxf(0.0, 1.0 - dt * 2.5)
		_vel[i] = v
		var p := _pos[i] + (drift + v) * dt
		if p.x < FIELD.position.x:
			p.x = FIELD.end.x
			p.y = _rng.randf_range(FIELD.position.y, FIELD.end.y)
		elif p.x > FIELD.end.x:
			p.x = FIELD.position.x
		if p.y < FIELD.position.y:
			p.y = FIELD.end.y
		elif p.y > FIELD.end.y:
			p.y = FIELD.position.y
		_pos[i] = p
		var speed := (drift + v).length()
		var stretch := 1.0 + speed * 0.02
		var s := 2.0 + depth * 3.5
		var t := Transform2D((drift + v).angle(), Vector2(s * stretch, s), 0.0, p)
		var o := i * 12
		_buffer[o] = t.x.x
		_buffer[o + 1] = t.y.x
		_buffer[o + 3] = t.origin.x
		_buffer[o + 4] = t.x.y
		_buffer[o + 5] = t.y.y
		_buffer[o + 7] = t.origin.y
		var heat := clampf(v.length() / 300.0, 0.0, 1.0)
		var c := Palette.PLAYER.lerp(Palette.GOLD, heat)
		var a := 0.12 + depth * 0.3 + heat * 0.4
		_buffer[o + 8] = c.r * (1.0 + heat)
		_buffer[o + 9] = c.g * (1.0 + heat)
		_buffer[o + 10] = c.b * (1.0 + heat)
		_buffer[o + 11] = a
	_mmi.multimesh.buffer = _buffer
