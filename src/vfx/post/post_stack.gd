class_name PostStack
extends CanvasLayer
## The one ordered post-processing stack, drawn above the world and below
## the HUD (so the glow still sees it and the HUD stays crisp):
##   1. distortion  - shockwave rings + rail-gun line warps (hidden when idle)
##   2. grade       - chromatic pulse, screen flash, vignette (always on)
##   3. crt         - scanlines/curvature (F6, off by default)
## A BackBufferCopy sits between passes so each reads the previous result.

const ORDER: Array[StringName] = [&"distortion", &"grade", &"crt"]
const MAX_RINGS := 4
const MAX_LINES := 2

var profile: VfxProfile
var passes: Dictionary = {}
var crt_enabled := false

var _rings: Array[Dictionary] = []
var _lines: Array[Dictionary] = []
var _chroma := 0.0
var _chroma_peak := 0.0
var _chroma_time := 0.0
var _chroma_dur := 0.0
var _flash := 0.0
var _flash_peak := 0.0
var _flash_time := 0.0
var _flash_dur := 0.0


func _ready() -> void:
	layer = GlowSetup.CANVAS_MAX_LAYER
	process_mode = Node.PROCESS_MODE_ALWAYS
	if profile == null:
		profile = VfxBus.profile if VfxBus.profile else VfxProfile.new()
	_build()
	EventBus.distortion_requested.connect(_on_distortion)
	EventBus.post_pulse_requested.connect(_on_pulse)


func _build() -> void:
	var shaders := {
		&"distortion": preload("res://assets/vfx/shaders/post_distortion.gdshader"),
		&"grade": preload("res://assets/vfx/shaders/post_grade.gdshader"),
		&"crt": preload("res://assets/vfx/shaders/post_crt.gdshader"),
	}
	for i in ORDER.size():
		var id := ORDER[i]
		if i > 0:
			var copy := BackBufferCopy.new()
			copy.copy_mode = BackBufferCopy.COPY_MODE_VIEWPORT
			copy.name = "CopyBefore_%s" % id
			add_child(copy)
		var rect := ColorRect.new()
		rect.name = String(id).capitalize()
		rect.set_anchors_preset(Control.PRESET_FULL_RECT)
		rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var mat := ShaderMaterial.new()
		mat.shader = shaders[id]
		rect.material = mat
		add_child(rect)
		passes[id] = rect
	passes[&"distortion"].visible = false
	passes[&"crt"].visible = false


func pass_order() -> Array[StringName]:
	var out: Array[StringName] = []
	for child in get_children():
		for id in passes:
			if passes[id] == child:
				out.append(id)
	return out


func backbuffer_copy_count() -> int:
	var n := 0
	for child in get_children():
		if child is BackBufferCopy:
			n += 1
	return n


func set_crt(enabled: bool) -> void:
	crt_enabled = enabled and profile.post_crt
	passes[&"crt"].visible = crt_enabled


func active_rings() -> int:
	return _rings.size()


func _on_distortion(shape: StringName, pos: Vector2, data: Dictionary) -> void:
	if not profile.post_distortion:
		return
	var entry := {"pos": pos, "to": data.get("to", pos), "radius": float(data.get("radius", 200.0)),
		"strength": float(data.get("strength", 0.03)), "duration": maxf(0.05, float(data.get("duration", 0.4))),
		"t": 0.0}
	if shape == &"line":
		_lines.append(entry)
		while _lines.size() > MAX_LINES:
			_lines.pop_front()
	else:
		_rings.append(entry)
		while _rings.size() > mini(MAX_RINGS, profile.max_shockwaves):
			_rings.pop_front()


func _on_pulse(chroma: float, flash: float, duration: float) -> void:
	if Settings.reduced_motion():
		return
	if chroma > _chroma:
		_chroma_peak = chroma
		_chroma_time = 0.0
		_chroma_dur = maxf(duration, 0.01)
	if flash > _flash:
		_flash_peak = flash
		_flash_time = 0.0
		_flash_dur = maxf(duration, 0.01)


func _process(delta: float) -> void:
	advance(delta)


func advance(delta: float) -> void:
	var size := get_viewport().get_visible_rect().size if is_inside_tree() else Vector2(1280, 720)
	var dist: ShaderMaterial = passes[&"distortion"].material
	var ring_data: Array[Vector4] = []
	for r in _rings:
		r.t += delta
	_rings = _rings.filter(func(r: Dictionary) -> bool: return r.t < r.duration)
	for i in MAX_RINGS:
		if i < _rings.size():
			var r: Dictionary = _rings[i]
			var k: float = r.t / r.duration
			var uv: Vector2 = _to_uv(r.pos, size)
			ring_data.append(Vector4(uv.x, uv.y, r.radius / size.y * (1.0 - pow(1.0 - k, 2.0)), r.strength * (1.0 - k)))
		else:
			ring_data.append(Vector4.ZERO)
	for l in _lines:
		l.t += delta
	_lines = _lines.filter(func(l: Dictionary) -> bool: return l.t < l.duration)
	var line_data: Array[Vector4] = []
	var strengths := Vector2.ZERO
	for i in MAX_LINES:
		if i < _lines.size():
			var l: Dictionary = _lines[i]
			var a: Vector2 = _to_uv(l.pos, size)
			var b: Vector2 = _to_uv(l.to, size)
			line_data.append(Vector4(a.x, a.y, b.x, b.y))
			strengths[i] = l.strength * (1.0 - l.t / l.duration)
		else:
			line_data.append(Vector4.ZERO)
	dist.set_shader_parameter("rings", ring_data)
	dist.set_shader_parameter("lines", line_data)
	dist.set_shader_parameter("line_strength", strengths)
	dist.set_shader_parameter("aspect", size.x / size.y)
	passes[&"distortion"].visible = not _rings.is_empty() or not _lines.is_empty()

	_chroma_time += delta
	_chroma = _chroma_peak * maxf(0.0, 1.0 - _chroma_time / maxf(_chroma_dur, 0.01))
	_flash_time += delta
	_flash = _flash_peak * maxf(0.0, 1.0 - _flash_time / maxf(_flash_dur, 0.01))
	var grade: ShaderMaterial = passes[&"grade"].material
	grade.set_shader_parameter("chroma", _chroma)
	grade.set_shader_parameter("flash", _flash)


func _to_uv(world: Vector2, size: Vector2) -> Vector2:
	var screen := world
	if is_inside_tree():
		screen = get_viewport().get_canvas_transform() * world
	return screen / size


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("toggle_crt"):
		set_crt(not crt_enabled)
