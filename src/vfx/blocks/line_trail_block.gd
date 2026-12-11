class_name LineTrailBlock
extends VfxBlock
## World-space ribbon behind an attached node (missile smoke, option glow).
## Records the instance position each tick into a fixed-size ring, draws it
## as a tapered Line2D with a colour gradient, and after stop() eats its own
## tail until empty. An optional additive core line gives a hot exhaust.

const KNOWN_PARAMS: Array[String] = ["width", "points", "colors", "core_color", "core_width",
	"core_points", "blend", "spacing"]

var _line: Line2D
var _core: Line2D
var _max_points := 18
var _history := PackedVector2Array()
var _stopped := false
var _since := 0.0


func _build() -> void:
	_max_points = int(p("points", 18))
	_line = _make(float(p("width", 10.0)), p("colors", [Color(0.5, 0.5, 0.6, 0.6), Color(0.3, 0.3, 0.35, 0.0)]),
		String(p("blend", "mix")))
	if p("core_color", null) != null:
		var core_color := VfxBlock.color_param(p("core_color", Color(2, 1.2, 0.4)), Color(2, 1.2, 0.4))
		_core = _make(float(p("core_width", 3.0)), [core_color, Color(core_color, 0.0)], "add")


func _make(width: float, colors: Array, blend: String) -> Line2D:
	var line := Line2D.new()
	line.top_level = true
	line.width = width
	line.joint_mode = Line2D.LINE_JOINT_ROUND
	line.begin_cap_mode = Line2D.LINE_CAP_ROUND
	var curve := Curve.new()
	curve.add_point(Vector2(0, 0.2))
	curve.add_point(Vector2(1, 1.0))
	line.width_curve = curve
	var grad := Gradient.new()
	grad.colors = PackedColorArray([VfxBlock.color_param(colors[colors.size() - 1], Color.TRANSPARENT),
		VfxBlock.color_param(colors[0], Color.WHITE)])
	line.gradient = grad
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD if blend == "add" else CanvasItemMaterial.BLEND_MODE_MIX
	line.material = mat
	add_child(line)
	return line


func _start() -> void:
	_stopped = false
	_history = PackedVector2Array()
	_since = 0.0
	_record()


func _tick(dt: float) -> void:
	_since += dt
	if _since >= float(p("spacing", 1.0 / 60.0)):
		_since = 0.0
		if _stopped:
			if not _history.is_empty():
				_history.remove_at(0)
		else:
			_record()
	_line.points = _history
	if _core:
		var n := mini(_history.size(), int(p("core_points", 6)))
		_core.points = _history.slice(_history.size() - n)


func _record() -> void:
	_history.append(get_parent().global_position)
	if _history.size() > _max_points:
		_history.remove_at(0)


func _stop() -> void:
	_stopped = true


func _reset() -> void:
	_history = PackedVector2Array()
	_line.points = _history
	if _core:
		_core.points = _history


func _finished() -> bool:
	return _stopped and _history.size() <= 1


func history_size() -> int:
	return _history.size()
