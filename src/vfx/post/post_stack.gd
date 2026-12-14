class_name PostStack
extends CanvasLayer
## The one ordered post-processing stack, drawn above the world and below
## the HUD (so the glow still sees it and the HUD stays crisp):
##   1. heat_haze   - screen-space heat shimmer rects behind engines/beams (hidden when idle)
##   2. distortion  - shockwave rings + rail-gun line warps (hidden when idle)
##   3. grade       - chromatic pulse, screen flash, vignette (pulse only on WebGL)
##   4. crt         - scanlines/curvature (F6, off by default)
## A BackBufferCopy sits between passes so each reads the previous result.

const ORDER: Array[StringName] = [&"heat_haze", &"distortion", &"grade", &"crt"]
const MAX_RINGS := 4
const MAX_LINES := 2
const MAX_HAZE_SLOTS := 8
const DEFAULT_MAX_HAZE_REGIONS := 4
const DEFAULT_HAZE_STRENGTH := 0.008
const DEFAULT_HAZE_SPEED := 2.4
const DEFAULT_HAZE_SCALE := 14.0
const DEFAULT_HAZE_FEATHER := 0.22
## Recently applied flash intensities kept for diagnostics and tests. Bounded so
## a long run cannot grow the history without limit.
const FLASH_HISTORY_MAX := 32

static var _instances: Array[PostStack] = []

## Cap on concurrent heat-haze regions drawn by the haze pass (0..MAX_HAZE_SLOTS).
@export_range(0, MAX_HAZE_SLOTS) var max_haze_regions: int = DEFAULT_MAX_HAZE_REGIONS

var profile: VfxProfile
var passes: Dictionary = {}
var crt_enabled := false

var _copies: Dictionary = {}
var _haze_regions: Array[Dictionary] = []
var _next_haze_id := 0
var _haze_time := 0.0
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
## Photosensitivity guard for the flash half of a pulse. Per instance, created in
## `_ready`; chroma never goes through it.
var _flash_limiter: FlashLimiter = null
var _last_flash_applied := 0.0
var _applied_flashes: Array[float] = []


static func active() -> PostStack:
	for i in range(_instances.size() - 1, -1, -1):
		var inst: PostStack = _instances[i]
		if is_instance_valid(inst) and inst.is_inside_tree():
			return inst
		_instances.remove_at(i)
	return null


func _enter_tree() -> void:
	if not _instances.has(self):
		_instances.append(self)


func _exit_tree() -> void:
	_instances.erase(self)


func _ready() -> void:
	layer = GlowSetup.CANVAS_MAX_LAYER
	process_mode = Node.PROCESS_MODE_ALWAYS
	_flash_limiter = FlashLimiter.new()
	if profile == null:
		profile = VfxBus.profile if VfxBus.profile else VfxProfile.new()
	_build()
	EventBus.distortion_requested.connect(_on_distortion)
	EventBus.post_pulse_requested.connect(_on_pulse)


func _build() -> void:
	var shaders := {
		&"heat_haze": preload("res://assets/vfx/shaders/heat_haze.gdshader"),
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
			_copies[id] = copy
		var rect := ColorRect.new()
		rect.name = String(id).capitalize()
		rect.set_anchors_preset(Control.PRESET_FULL_RECT)
		rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var mat := ShaderMaterial.new()
		mat.shader = shaders[id]
		rect.material = mat
		add_child(rect)
		passes[id] = rect
	passes[&"heat_haze"].visible = false
	passes[&"distortion"].visible = false
	passes[&"grade"].visible = not profile.web_budget
	passes[&"crt"].visible = false
	_sync_copy_visibility()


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


## Flash intensity actually applied by the most recent pulse (post-limiter).
func last_flash_applied() -> float:
	return _last_flash_applied


## Copy of the recently applied flash intensities, oldest first.
func applied_flashes() -> Array[float]:
	var out: Array[float] = []
	out.assign(_applied_flashes)
	return out


func _record_applied_flash(value: float) -> void:
	_last_flash_applied = value
	_applied_flashes.append(value)
	while _applied_flashes.size() > FLASH_HISTORY_MAX:
		_applied_flashes.pop_front()


## Cosmetic monotonic clock for the flash limiter, never gameplay state.
func _flash_now_s() -> float:
	return float(Time.get_ticks_msec()) / 1000.0


func set_crt(enabled: bool) -> void:
	crt_enabled = enabled and profile.post_crt
	passes[&"crt"].visible = crt_enabled
	_sync_copy_visibility()


func active_rings() -> int:
	return _rings.size()


func active_haze_regions() -> int:
	return _haze_regions.size()


func haze_region_cap() -> int:
	return clampi(max_haze_regions, 0, MAX_HAZE_SLOTS)


func register_heat_haze(rect: Rect2, params: Dictionary = {}) -> int:
	var cap := haze_region_cap()
	if cap <= 0:
		return 0
	_next_haze_id += 1
	var entry := {
		"id": _next_haze_id,
		"rect": rect,
		"strength": maxf(0.0, float(params.get("strength", DEFAULT_HAZE_STRENGTH))),
		"speed": float(params.get("speed", DEFAULT_HAZE_SPEED)),
		"scale": maxf(0.1, float(params.get("scale", DEFAULT_HAZE_SCALE))),
		"feather": clampf(float(params.get("feather", DEFAULT_HAZE_FEATHER)), 0.001, 0.5),
		"screen_space": bool(params.get("screen_space", false)),
	}
	_haze_regions.append(entry)
	while _haze_regions.size() > cap:
		_haze_regions.pop_front()
	_sync_haze_visibility()
	return _next_haze_id


func update_heat_haze(handle: int, rect: Rect2, strength: float = -1.0) -> void:
	for r in _haze_regions:
		if int(r["id"]) == handle:
			r["rect"] = rect
			if strength >= 0.0:
				r["strength"] = strength
			return


func unregister_heat_haze(handle: int) -> void:
	if handle <= 0:
		return
	for i in _haze_regions.size():
		if int(_haze_regions[i]["id"]) == handle:
			_haze_regions.remove_at(i)
			break
	_sync_haze_visibility()


func clear_heat_haze() -> void:
	_haze_regions.clear()
	_sync_haze_visibility()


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
	var reduced := AccessibilityOptions.flashes_reduced()
	_flash_limiter.set_reduced_flashing(reduced)
	if Settings.reduced_motion():
		return
	var allowed := _flash_limiter.request(_flash_now_s(), flash)
	if reduced:
		# The accessibility option fully cuts the screen flash, as it did before
		# the limiter; the request still ages the limiter's rolling window.
		_record_applied_flash(0.0)
		return
	_record_applied_flash(allowed)
	if chroma > _chroma:
		_chroma_peak = chroma
		_chroma_time = 0.0
		_chroma_dur = maxf(duration, 0.01)
	if allowed > _flash:
		_flash_peak = allowed
		_flash_time = 0.0
		_flash_dur = maxf(duration, 0.01)


func _process(delta: float) -> void:
	advance(delta)


func advance(delta: float) -> void:
	if profile.post_distortion:
		_advance_distortion(delta)
	_advance_grade(delta)
	_sync_copy_visibility()


func _advance_distortion(delta: float) -> void:
	var size := get_viewport().get_visible_rect().size if is_inside_tree() else Vector2(1280, 720)
	_advance_heat_haze(delta, size)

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


func _advance_grade(delta: float) -> void:
	if Settings.reduced_motion():
		_chroma = 0.0
		_chroma_peak = 0.0
		_flash = 0.0
		_flash_peak = 0.0
	else:
		_chroma_time += delta
		_chroma = _chroma_peak * maxf(0.0, 1.0 - _chroma_time / maxf(_chroma_dur, 0.01))
		_flash_time += delta
		_flash = _flash_peak * maxf(0.0, 1.0 - _flash_time / maxf(_flash_dur, 0.01))
	if profile.web_budget:
		passes[&"grade"].visible = _flash > 0.0 or _chroma > 0.0
		if not passes[&"grade"].visible:
			return
	var grade: ShaderMaterial = passes[&"grade"].material
	grade.set_shader_parameter("chroma", _chroma)
	grade.set_shader_parameter("flash", _flash)


func _advance_heat_haze(delta: float, size: Vector2) -> void:
	var cap := haze_region_cap()
	while _haze_regions.size() > cap:
		_haze_regions.pop_front()
	var haze_mat: ShaderMaterial = passes[&"heat_haze"].material
	var haze_vis := _should_draw_haze()
	passes[&"heat_haze"].visible = haze_vis
	if not haze_vis:
		haze_mat.set_shader_parameter("region_count", 0)
		return
	_haze_time += delta
	var rects: Array[Vector4] = []
	var params: Array[Vector4] = []
	var count := mini(_haze_regions.size(), MAX_HAZE_SLOTS)
	for i in MAX_HAZE_SLOTS:
		if i < count:
			var r: Dictionary = _haze_regions[i]
			rects.append(_rect_to_uv(r["rect"] as Rect2, size, bool(r["screen_space"])))
			params.append(Vector4(float(r["strength"]), float(r["speed"]), float(r["scale"]), float(r["feather"])))
		else:
			rects.append(Vector4.ZERO)
			params.append(Vector4.ZERO)
	haze_mat.set_shader_parameter("region_rects", rects)
	haze_mat.set_shader_parameter("region_params", params)
	haze_mat.set_shader_parameter("region_count", count)
	haze_mat.set_shader_parameter("haze_time", _haze_time)
	haze_mat.set_shader_parameter("aspect", size.x / size.y)


func _should_draw_haze() -> bool:
	if _haze_regions.is_empty():
		return false
	if Settings.reduced_motion():
		return false
	if profile != null and not profile.post_distortion:
		return false
	if haze_region_cap() <= 0:
		return false
	return true


func _sync_haze_visibility() -> void:
	if not passes.has(&"heat_haze"):
		return
	passes[&"heat_haze"].visible = _should_draw_haze()
	_sync_copy_visibility()


func _sync_copy_visibility() -> void:
	if _copies.has(&"distortion"):
		var haze_vis: bool = passes.has(&"heat_haze") and (passes[&"heat_haze"] as CanvasItem).visible
		var dist_vis: bool = passes.has(&"distortion") and (passes[&"distortion"] as CanvasItem).visible
		(_copies[&"distortion"] as BackBufferCopy).visible = haze_vis and dist_vis
		(_copies[&"grade"] as BackBufferCopy).visible = passes[&"grade"].visible
		(_copies[&"crt"] as BackBufferCopy).visible = crt_enabled


func _rect_to_uv(rect: Rect2, size: Vector2, screen_space: bool) -> Vector4:
	var a: Vector2 = rect.position / size if screen_space else _to_uv(rect.position, size)
	var b: Vector2 = rect.end / size if screen_space else _to_uv(rect.end, size)
	var tl := Vector2(minf(a.x, b.x), minf(a.y, b.y))
	var br := Vector2(maxf(a.x, b.x), maxf(a.y, b.y))
	return Vector4(tl.x, tl.y, maxf(0.0, br.x - tl.x), maxf(0.0, br.y - tl.y))


func _to_uv(world: Vector2, size: Vector2) -> Vector2:
	var screen := world
	if is_inside_tree():
		screen = get_viewport().get_canvas_transform() * world
	return screen / size


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("toggle_crt"):
		set_crt(not crt_enabled)
