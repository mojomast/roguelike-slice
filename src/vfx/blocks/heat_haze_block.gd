class_name HeatHazeBlock
extends VfxBlock
## Registers a rectangular screen-space heat-haze region (behind boss engines
## or over sustained beams) with the active PostStack. Continuous when
## duration <= 0 (held until stop/reset); timed when duration > 0.

const KNOWN_PARAMS: Array[String] = [
	"size", "offset", "strength", "speed", "scale", "feather", "duration", "screen_space"
]

const DEFAULT_SIZE := Vector2(180.0, 96.0)

var _stack: PostStack
var _handle := 0
var _size := DEFAULT_SIZE
var _offset := Vector2.ZERO
var _strength := PostStack.DEFAULT_HAZE_STRENGTH
var _speed := PostStack.DEFAULT_HAZE_SPEED
var _scale := PostStack.DEFAULT_HAZE_SCALE
var _feather := PostStack.DEFAULT_HAZE_FEATHER
var _duration := 0.0
var _screen_space := false
var _use_custom_rect := false
var _custom_rect := Rect2()
var _stopped := false


func _start() -> void:
	_stopped = false
	_use_custom_rect = false
	_size = _vec2_param("size", DEFAULT_SIZE)
	if opts.has("size") and opts["size"] is Vector2:
		_size = opts["size"] as Vector2
	if opts.has("length"):
		_size.x = maxf(1.0, float(opts["length"]))
	if opts.has("width"):
		_size.y = maxf(1.0, float(opts["width"]))
	_offset = _vec2_param("offset", Vector2.ZERO)
	_strength = maxf(0.0, float(p("strength", PostStack.DEFAULT_HAZE_STRENGTH)) * intensity())
	_speed = float(p("speed", PostStack.DEFAULT_HAZE_SPEED))
	_scale = maxf(0.1, float(p("scale", PostStack.DEFAULT_HAZE_SCALE)))
	_feather = clampf(float(p("feather", PostStack.DEFAULT_HAZE_FEATHER)), 0.001, 0.5)
	_duration = maxf(0.0, float(p("duration", 0.0)))
	_screen_space = bool(opts.get("screen_space", p("screen_space", false)))
	if opts.has("rect") and opts["rect"] is Rect2:
		_use_custom_rect = true
		_custom_rect = opts["rect"] as Rect2
	_stack = _resolve_stack()
	if _stack != null:
		_handle = _stack.register_heat_haze(_compute_rect(), {
			"strength": _strength,
			"speed": _speed,
			"scale": _scale,
			"feather": _feather,
			"screen_space": _screen_space,
		})


func set_param(key: StringName, value: Variant) -> void:
	if key == &"size" and value is Vector2:
		_size = value as Vector2
		_use_custom_rect = false
	elif key == &"length":
		_size.x = maxf(1.0, float(value))
		_use_custom_rect = false
	elif key == &"width":
		_size.y = maxf(1.0, float(value))
		_use_custom_rect = false
	elif key == &"strength":
		_strength = maxf(0.0, float(value))
	elif key == &"rect" and value is Rect2:
		_use_custom_rect = true
		_custom_rect = value as Rect2
	else:
		return
	_sync_region()


func _tick(_dt: float) -> void:
	if _duration > 0.0 and elapsed >= _duration:
		_release_region()
		return
	_sync_region()


func _stop() -> void:
	_stopped = true
	_release_region()


func _reset() -> void:
	_release_region()
	_stack = null
	_stopped = false
	_use_custom_rect = false


func _exit_tree() -> void:
	_release_region()


func _finished() -> bool:
	if _stopped:
		return true
	if _duration > 0.0:
		return elapsed >= _duration
	return false


func _resolve_stack() -> PostStack:
	var candidate: Variant = opts.get("post_stack", null)
	if candidate is PostStack and is_instance_valid(candidate):
		return candidate as PostStack
	return PostStack.active()


func _compute_rect() -> Rect2:
	if _use_custom_rect:
		return _custom_rect
	var center := global_position + _offset.rotated(global_rotation)
	return Rect2(center - _size * 0.5, _size)


func _sync_region() -> void:
	if _handle <= 0 or not is_instance_valid(_stack):
		return
	_stack.update_heat_haze(_handle, _compute_rect(), _strength)


func _release_region() -> void:
	if _handle > 0 and is_instance_valid(_stack):
		_stack.unregister_heat_haze(_handle)
	_handle = 0


func _vec2_param(key: String, fallback: Vector2) -> Vector2:
	var v: Variant = p(key, fallback)
	if v is Vector2:
		return v as Vector2
	return fallback
