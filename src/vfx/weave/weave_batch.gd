class_name WeaveBatch
extends MultiMeshInstance2D
## One draw for tracers, filaments, particles and sigils. Keep the packed CPU
## mirror for headless checks; never resize or read back a GPU buffer in play.

const SHOT_BUDGET := 512
# Enough for all 32 simultaneous signature emitters even at 32 primitives
# each. Filaments and loose particles may only spend unreserved space.
const CAP := SHOT_BUDGET + 1024
const STRIDE := 16
var buffer := PackedFloat32Array()
var count := 0
var dropped := 0
var clock := 0.0
var quiet := false
var detail := true


func _init() -> void:
	buffer.resize(CAP * STRIDE)
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_2D
	multimesh.use_colors = true
	multimesh.use_custom_data = true
	multimesh.mesh = quad
	multimesh.instance_count = CAP
	multimesh.visible_instance_count = 0
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://assets/vfx/shaders/weave.gdshader")
	material = mat


func begin(time: float, reduced: bool, full: bool) -> void:
	count = 0
	dropped = 0
	clock = 0.0 if reduced else time
	quiet = reduced
	detail = full


func submit() -> void:
	if count > 0:
		(material as ShaderMaterial).set_shader_parameter(&"phase", clock)
		multimesh.buffer = buffer
	multimesh.visible_instance_count = count


func line(start: Vector2, end: Vector2, width: float, color: Color) -> void:
	var d := end - start
	_write((start + end) * 0.5, d.angle(), d.length(), width * 4.0, color, 0.0)


func gem(center: Vector2, length: float, width: float, rotation_angle: float, color: Color) -> void:
	_write(center, rotation_angle, length * 1.4, width * 2.5, color, 1.0)


func ring(center: Vector2, radius: float, width: float, color: Color) -> void:
	arc(center, radius, 0.0, TAU, width, color)


func arc(center: Vector2, radius: float, start_angle: float, span: float, width: float, color: Color) -> void:
	var extent := maxf(radius + 3.0 * width, 1.0)
	_write(center, start_angle + span * 0.5, extent * 2.0, extent * 2.0, color,
			2.0, radius / extent, width / extent, minf(absf(span) * 0.5, PI))


func core(at: Vector2, angle: float, length: float, width: float, mask: int, a: Color, b: Color) -> void:
	_write(at, angle, length, width, a, 4.0 + mask, b.r, b.g, b.b)


func _write(at: Vector2, angle: float, w: float, h: float, c: Color, mode: float,
		p: float = 0.0, q: float = 0.0, s: float = 0.0) -> void:
	if count >= CAP:
		dropped += 1
		return
	var dir := Vector2.from_angle(angle)
	var i := count * STRIDE
	buffer[i] = dir.x * w
	buffer[i + 1] = -dir.y * h
	buffer[i + 3] = at.x
	buffer[i + 4] = dir.y * w
	buffer[i + 5] = dir.x * h
	buffer[i + 7] = at.y
	buffer[i + 8] = c.r
	buffer[i + 9] = c.g
	buffer[i + 10] = c.b
	buffer[i + 11] = c.a
	buffer[i + 12] = mode
	buffer[i + 13] = p
	buffer[i + 14] = q
	buffer[i + 15] = s
	count += 1
