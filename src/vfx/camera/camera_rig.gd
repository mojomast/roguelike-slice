class_name CameraRig
extends Camera2D
## Trauma screen shake (Eiserloh): trauma 0..1 from EventBus.shake_requested,
## offset = trauma^2 * noise, decaying in real time so it keeps playing
## during hit-stop and pause. Also handles zoom punches. Render-only: it
## never touches the simulation.

@export var max_offset := Vector2(18, 12)
@export var max_roll_deg := 1.6
@export var decay_per_second := 1.6
@export var reduced_motion := false

var trauma := 0.0
var _zoom_kick := 0.0
var _noise := FastNoiseLite.new()
var _time := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	anchor_mode = Camera2D.ANCHOR_MODE_DRAG_CENTER
	position = Vector2(640, 360)
	ignore_rotation = false
	_noise.seed = 7
	_noise.frequency = 2.0
	EventBus.shake_requested.connect(add_trauma)
	EventBus.zoom_punch_requested.connect(zoom_punch)


func add_trauma(amount: float) -> void:
	var scale := 0.0 if Settings.reduced_motion() else Settings.shake_scale()
	trauma = clampf(trauma + amount * scale, 0.0, 1.0)


func zoom_punch(amount: float) -> void:
	if Settings.reduced_motion():
		return
	_zoom_kick = maxf(_zoom_kick, amount)


func _process(delta: float) -> void:
	advance(delta)


func advance(delta: float) -> void:
	_time += delta
	trauma = maxf(0.0, trauma - decay_per_second * delta)
	_zoom_kick = maxf(0.0, _zoom_kick - delta * 0.5)
	var k := trauma * trauma * (0.0 if reduced_motion or Settings.reduced_motion() else 1.0) \
		* Settings.shake_scale()
	offset = Vector2(max_offset.x * k * _noise.get_noise_2d(_time * 30.0, 0.0),
		max_offset.y * k * _noise.get_noise_2d(0.0, _time * 30.0))
	rotation = deg_to_rad(max_roll_deg) * k * _noise.get_noise_2d(_time * 30.0, 100.0)
	zoom = Vector2.ONE * (1.0 + _zoom_kick)
