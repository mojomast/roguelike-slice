class_name RibbonTrailBlock
extends VfxBlock
## MultiMesh ribbon for many simultaneous trails (missiles, options). The
## point history is a fixed ring buffer preallocated at build time, so a
## running trail never resizes or allocates. Every segment is one MultiMesh
## instance: no node per segment and still one draw call per trail.

const KNOWN_PARAMS: Array[String] = ["points", "width", "colors", "color", "blend", "spacing",
	"intensity", "texture"]

const RIBBON_SHADER := preload("res://assets/vfx/shaders/ribbon.gdshader")

var _mmi: MultiMeshInstance2D
var _mm: MultiMesh
var _points := PackedVector2Array()
var _buffer := PackedFloat32Array()
var _palette: Array[Color] = []
var _ramp := PackedColorArray()
var _capacity := 32
var _segments := 31
var _head := 0
var _count := 0
var _total := 0
var _since := 0.0
var _stopped := false
var _interval := 1.0 / 60.0
var _allocations := 0


func _build() -> void:
	_capacity = maxi(int(p("points", 32)), 2)
	_segments = _capacity - 1
	_interval = maxf(float(p("spacing", 1.0 / 60.0)), 0.0001)
	_points.resize(_capacity)
	_buffer.resize(_segments * 12)
	_ramp.resize(_segments)
	_allocations = 2
	var raw: Array = p("colors", [Color(0.3, 0.3, 0.35, 0.0), Color(0.8, 0.75, 0.7, 0.55)])
	for c in raw:
		_palette.append(VfxBlock.color_param(c, Color.WHITE))
	_build_ramp()
	_mmi = MultiMeshInstance2D.new()
	_mm = MultiMesh.new()
	_mm.transform_format = MultiMesh.TRANSFORM_2D
	_mm.use_colors = true
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	_mm.mesh = quad
	_mm.instance_count = _segments
	_mmi.multimesh = _mm
	if def.material:
		_mmi.material = def.material
	else:
		var mat := ShaderMaterial.new()
		mat.shader = RIBBON_SHADER
		mat.set_shader_parameter(&"color", VfxBlock.color_param(p("color", Color.WHITE), Color.WHITE))
		mat.set_shader_parameter(&"intensity", float(p("intensity", 2.0)))
		_mmi.material = mat
	if def.texture:
		_mmi.texture = def.texture
	add_child(_mmi)


func _build_ramp() -> void:
	for i in _segments:
		var t := float(i) / maxf(1.0, float(_segments - 1))
		_ramp[i] = _sample_ramp(t)


func _sample_ramp(t: float) -> Color:
	var n := _palette.size()
	if n == 0:
		return Color.WHITE
	if n == 1:
		return _palette[0]
	var f := clampf(t, 0.0, 1.0) * float(n - 1)
	var i := clampi(int(floor(f)), 0, n - 2)
	return _palette[i].lerp(_palette[i + 1], f - float(i))


func _start() -> void:
	_stopped = false
	_since = 0.0
	_head = 0
	_count = 0
	_total = 0
	modulate = tint()
	record_at(get_parent().global_position)


func _tick(dt: float) -> void:
	if _stopped:
		return
	_since += dt
	while _since >= _interval:
		_since -= _interval
		record_at(get_parent().global_position)


## Append one world-space point. Overwrites the oldest point once full.
func record_at(point: Vector2) -> void:
	_points[_head] = point
	_head = (_head + 1) % _capacity
	if _count < _capacity:
		_count += 1
	_total += 1
	_write_mesh()


func _write_mesh() -> void:
	var seg := maxi(_count - 1, 0)
	if seg <= 0:
		_mm.visible_instance_count = 0
		return
	var width := float(p("width", 10.0)) * intensity()
	for i in seg:
		var a := _point_at(i)
		var b := _point_at(i + 1)
		var d := b - a
		var length := maxf(d.length(), 0.001)
		var mid := (a + b) * 0.5
		var angle := d.angle()
		var cs := cos(angle)
		var sn := sin(angle)
		var rank := seg - 1 - i
		var c := _ramp[_segments - 1 - clampi(rank, 0, _segments - 1)]
		var o := i * 12
		_buffer[o] = cs * length
		_buffer[o + 1] = -sn * width
		_buffer[o + 3] = mid.x
		_buffer[o + 4] = sn * length
		_buffer[o + 5] = cs * width
		_buffer[o + 7] = mid.y
		_buffer[o + 8] = c.r
		_buffer[o + 9] = c.g
		_buffer[o + 10] = c.b
		_buffer[o + 11] = c.a
	_mm.buffer = _buffer
	_mm.visible_instance_count = seg


func _point_at(index: int) -> Vector2:
	if _count < _capacity:
		return _points[index]
	return _points[(_head + index) % _capacity]


func _stop() -> void:
	_stopped = true


func _reset() -> void:
	_stopped = false
	_since = 0.0
	_head = 0
	_count = 0
	_total = 0
	if _mm:
		_mm.visible_instance_count = 0


func _finished() -> bool:
	return false


func capacity() -> int:
	return _capacity


func point_count() -> int:
	return _count


func total_recorded() -> int:
	return _total


func allocation_count() -> int:
	return _allocations


func record_interval() -> float:
	return _interval


## Ordered from oldest to newest, independent of where the ring wrapped.
func point_at(index: int) -> Vector2:
	return _point_at(index)
