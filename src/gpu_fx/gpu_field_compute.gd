class_name GpuFieldCompute
extends RefCounted

const SHADER_PATH := "res://assets/vfx/shaders/compute/neon_storm.glsl"
const WORKGROUP_SIZE := 64
const MAX_IMPULSES_PER_FRAME := 16
const MAX_PENDING_IMPULSES := 256
const PARAMS_BYTES := 320
const PARAM_DT := 48
const PARAM_MOTE_COUNT := 52
const PARAM_IMPULSE_COUNT := 56
const PARAM_FRAME_INDEX := 60
const PARAM_IMPULSES := 64
const USEC_TO_MS := 0.001

var initialization_error := ""
var last_dispatch_time_ms := 0.0
var _rd: RenderingDevice
var _capacity := 0
var _field := Rect2()
var _ready := false
var _frame_index := 0
var _pos_buffer := RID()
var _vel_buffer := RID()
var _depth_buffer := RID()
var _params_buffer := RID()
var _output_buffer := RID()
var _shader := RID()
var _pipeline := RID()
var _uniform_set := RID()
var _texture: Texture2DRD
var _params_bytes := PackedByteArray()
var _impulses := PackedVector4Array()
var _impulse_head := 0
var _impulse_count := 0


func initialize(mote_count: int, field: Rect2, cool_color: Color, warm_color: Color) -> bool:
	initialization_error = ""
	var method := str(RenderingServer.get_current_rendering_method())
	if method not in ["forward_plus", "mobile"] or DisplayServer.get_name() == "headless":
		return false
	_rd = RenderingServer.get_rendering_device()
	if _rd == null:
		return false
	_capacity = maxi(1, mote_count)
	_field = field
	_params_bytes.resize(PARAMS_BYTES)
	_impulses.resize(MAX_PENDING_IMPULSES)
	_write_static_params(cool_color, warm_color)
	if not _create_pipeline():
		return _fail("compute shader or pipeline creation failed")
	if not _create_buffers():
		return _fail("storage or uniform buffer creation failed")
	if not _create_output_texture():
		return _fail("RGBA16F storage texture creation failed")
	if not _create_uniform_set():
		return _fail("uniform set creation failed")
	_ready = true
	return true


func is_ready() -> bool:
	return _ready


## Recolours the field and limits how many motes the shader draws. The buffers
## stay allocated; the next advance() uploads these bytes with the frame params.
func set_draw_style(cool_color: Color, warm_color: Color, visible_count: int) -> void:
	if not _ready:
		return
	_params_bytes.encode_float(16, cool_color.r)
	_params_bytes.encode_float(20, cool_color.g)
	_params_bytes.encode_float(24, cool_color.b)
	_params_bytes.encode_float(28, cool_color.a)
	_params_bytes.encode_float(32, warm_color.r)
	_params_bytes.encode_float(36, warm_color.g)
	_params_bytes.encode_float(40, warm_color.b)
	_params_bytes.encode_float(44, warm_color.a)
	_params_bytes.encode_u32(PARAM_MOTE_COUNT, clampi(visible_count, 1, _capacity))


func capacity() -> int:
	return _capacity if _ready else 0


func live_count() -> int:
	return _capacity if _ready else 0


func output_texture() -> Texture2DRD:
	return _texture


func impulse(at: Vector2, strength: float, radius: float) -> void:
	if not _ready or _impulse_count >= MAX_PENDING_IMPULSES:
		return
	var tail := (_impulse_head + _impulse_count) % MAX_PENDING_IMPULSES
	_impulses[tail] = Vector4(at.x, at.y, radius, strength)
	_impulse_count += 1


func advance(dt: float) -> void:
	last_dispatch_time_ms = 0.0
	if not _ready or _rd == null:
		return
	var started_usec := Time.get_ticks_usec()
	var batch_count := mini(_impulse_count, MAX_IMPULSES_PER_FRAME)
	_params_bytes.encode_float(PARAM_DT, dt)
	_params_bytes.encode_u32(PARAM_IMPULSE_COUNT, batch_count)
	_frame_index = (_frame_index + 1) % 1048576
	_params_bytes.encode_u32(PARAM_FRAME_INDEX, _frame_index)
	for i in batch_count:
		var impulse_value := _impulses[(_impulse_head + i) % MAX_PENDING_IMPULSES]
		var offset := PARAM_IMPULSES + i * 16
		_params_bytes.encode_float(offset, impulse_value.x)
		_params_bytes.encode_float(offset + 4, impulse_value.y)
		_params_bytes.encode_float(offset + 8, impulse_value.z)
		_params_bytes.encode_float(offset + 12, impulse_value.w)
	_rd.buffer_update(_params_buffer, 0, PARAMS_BYTES, _params_bytes)
	_rd.texture_clear(_output_buffer, Color(0.0, 0.0, 0.0, 0.0), 0, 1, 0, 1)
	var compute_list := _rd.compute_list_begin()
	_rd.compute_list_bind_compute_pipeline(compute_list, _pipeline)
	_rd.compute_list_bind_uniform_set(compute_list, _uniform_set, 0)
	var groups := int(ceil(float(_capacity) / float(WORKGROUP_SIZE)))
	_rd.compute_list_dispatch(compute_list, groups, 1, 1)
	_rd.compute_list_end()
	_impulse_head = (_impulse_head + batch_count) % MAX_PENDING_IMPULSES
	_impulse_count -= batch_count
	last_dispatch_time_ms = float(Time.get_ticks_usec() - started_usec) * USEC_TO_MS


func shutdown() -> void:
	_ready = false
	if _texture != null:
		_texture.texture_rd_rid = RID()
		_texture = null
	if _rd != null:
		if _uniform_set.is_valid():
			_rd.free_rid(_uniform_set)
		if _pipeline.is_valid():
			_rd.free_rid(_pipeline)
		if _shader.is_valid():
			_rd.free_rid(_shader)
		if _output_buffer.is_valid():
			_rd.free_rid(_output_buffer)
		if _params_buffer.is_valid():
			_rd.free_rid(_params_buffer)
		if _depth_buffer.is_valid():
			_rd.free_rid(_depth_buffer)
		if _vel_buffer.is_valid():
			_rd.free_rid(_vel_buffer)
		if _pos_buffer.is_valid():
			_rd.free_rid(_pos_buffer)
	_uniform_set = RID()
	_pipeline = RID()
	_shader = RID()
	_output_buffer = RID()
	_params_buffer = RID()
	_depth_buffer = RID()
	_vel_buffer = RID()
	_pos_buffer = RID()
	_rd = null
	_impulse_head = 0
	_impulse_count = 0


func _create_pipeline() -> bool:
	var shader_file := load(SHADER_PATH) as RDShaderFile
	if shader_file == null or not shader_file.base_error.is_empty():
		return false
	var spirv := shader_file.get_spirv()
	if spirv == null or not spirv.compile_error_compute.is_empty() or spirv.bytecode_compute.is_empty():
		return false
	_shader = _rd.shader_create_from_spirv(spirv, "Neon Storm")
	if not _shader.is_valid():
		return false
	_pipeline = _rd.compute_pipeline_create(_shader)
	return _pipeline.is_valid() and _rd.compute_pipeline_is_valid(_pipeline)


func _create_buffers() -> bool:
	var positions := PackedVector2Array()
	var velocities := PackedVector2Array()
	var depths := PackedFloat32Array()
	positions.resize(_capacity)
	velocities.resize(_capacity)
	depths.resize(_capacity)
	var rng := RandomNumberGenerator.new()
	rng.seed = 99
	for i in _capacity:
		positions[i] = Vector2(
			rng.randf_range(_field.position.x, _field.end.x),
			rng.randf_range(_field.position.y, _field.end.y)
		)
		depths[i] = rng.randf()
		velocities[i] = Vector2.ZERO
	_pos_buffer = _rd.storage_buffer_create(positions.to_byte_array().size(), positions.to_byte_array())
	_vel_buffer = _rd.storage_buffer_create(velocities.to_byte_array().size(), velocities.to_byte_array())
	_depth_buffer = _rd.storage_buffer_create(depths.to_byte_array().size(), depths.to_byte_array())
	_params_buffer = _rd.uniform_buffer_create(PARAMS_BYTES, _params_bytes)
	return _pos_buffer.is_valid() and _vel_buffer.is_valid() and _depth_buffer.is_valid() \
		and _params_buffer.is_valid()


func _create_output_texture() -> bool:
	var format := RDTextureFormat.new()
	format.format = RenderingDevice.DATA_FORMAT_R16G16B16A16_SFLOAT
	format.texture_type = RenderingDevice.TEXTURE_TYPE_2D
	format.width = int(_field.size.x)
	format.height = int(_field.size.y)
	format.depth = 1
	format.array_layers = 1
	format.mipmaps = 1
	format.usage_bits = RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT \
		| RenderingDevice.TEXTURE_USAGE_STORAGE_BIT \
		| RenderingDevice.TEXTURE_USAGE_CAN_COPY_TO_BIT
	if not _rd.texture_is_format_supported_for_usage(format.format, format.usage_bits):
		return false
	_output_buffer = _rd.texture_create(format, RDTextureView.new(), [])
	if not _output_buffer.is_valid():
		return false
	_rd.texture_clear(_output_buffer, Color(0.0, 0.0, 0.0, 0.0), 0, 1, 0, 1)
	_texture = Texture2DRD.new()
	_texture.texture_rd_rid = _output_buffer
	return true


func _create_uniform_set() -> bool:
	var pos_uniform := _make_uniform(RenderingDevice.UNIFORM_TYPE_STORAGE_BUFFER, 0, _pos_buffer)
	var vel_uniform := _make_uniform(RenderingDevice.UNIFORM_TYPE_STORAGE_BUFFER, 1, _vel_buffer)
	var depth_uniform := _make_uniform(RenderingDevice.UNIFORM_TYPE_STORAGE_BUFFER, 2, _depth_buffer)
	var params_uniform := _make_uniform(RenderingDevice.UNIFORM_TYPE_UNIFORM_BUFFER, 3, _params_buffer)
	var image_uniform := _make_uniform(RenderingDevice.UNIFORM_TYPE_IMAGE, 4, _output_buffer)
	_uniform_set = _rd.uniform_set_create(
		[pos_uniform, vel_uniform, depth_uniform, params_uniform, image_uniform], _shader, 0
	)
	return _uniform_set.is_valid()


func _make_uniform(type: int, binding: int, id: RID) -> RDUniform:
	var uniform := RDUniform.new()
	uniform.uniform_type = type
	uniform.binding = binding
	uniform.add_id(id)
	return uniform


func _write_static_params(cool_color: Color, warm_color: Color) -> void:
	_params_bytes.encode_float(0, _field.position.x)
	_params_bytes.encode_float(4, _field.position.y)
	_params_bytes.encode_float(8, _field.size.x)
	_params_bytes.encode_float(12, _field.size.y)
	_params_bytes.encode_float(16, cool_color.r)
	_params_bytes.encode_float(20, cool_color.g)
	_params_bytes.encode_float(24, cool_color.b)
	_params_bytes.encode_float(28, cool_color.a)
	_params_bytes.encode_float(32, warm_color.r)
	_params_bytes.encode_float(36, warm_color.g)
	_params_bytes.encode_float(40, warm_color.b)
	_params_bytes.encode_float(44, warm_color.a)
	_params_bytes.encode_u32(PARAM_MOTE_COUNT, _capacity)
	_params_bytes.encode_u32(PARAM_IMPULSE_COUNT, 0)
	_params_bytes.encode_u32(PARAM_FRAME_INDEX, 0)


func _fail(message: String) -> bool:
	initialization_error = message
	shutdown()
	return false
