class_name CameraRig
extends Camera2D
## Trauma screen shake (Eiserloh): trauma 0..1 from EventBus.shake_requested,
## offset = trauma^2 * noise, decaying in real time so it keeps playing
## during hit-stop and pause. Also handles zoom punches. Render-only: it
## never touches the simulation.

## Upper bound on the shake multiplier while reduced motion is active.
## Kept at 0.0 to match the accessibility contract in test_feature_hookup.gd.
const REDUCED_MOTION_SHAKE_CAP := 0.0
const ZOOM_DECAY_PER_SECOND := 0.5
const NOISE_SAMPLE_RATE := 30.0

@export var max_offset := Vector2(18, 12)
@export var max_roll_deg := 1.6
@export var decay_per_second := 1.6
@export var reduced_motion := false

var trauma := 0.0
## Render-only zoom/offset held by other systems (e.g. the typing lock-on).
## Defaults keep the shake-only behaviour unchanged.
var base_zoom := 1.0
var base_offset := Vector2.ZERO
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


func _is_reduced_motion() -> bool:
	return reduced_motion or Settings.reduced_motion()


func _effective_shake_scale() -> float:
	var scale := clampf(Settings.shake_scale(), 0.0, 1.0)
	if _is_reduced_motion():
		return minf(scale, REDUCED_MOTION_SHAKE_CAP)
	return scale


func add_trauma(amount: float) -> void:
	if amount <= 0.0:
		return
	var scale := _effective_shake_scale()
	if scale <= 0.0:
		return
	trauma = clampf(trauma + amount * scale, 0.0, 1.0)


func zoom_punch(amount: float) -> void:
	if _is_reduced_motion():
		_zoom_kick = 0.0
		return
	var scale := clampf(Settings.shake_scale(), 0.0, 1.0)
	if amount <= 0.0 or scale <= 0.0:
		return
	_zoom_kick = maxf(_zoom_kick, amount * scale)


func _process(delta: float) -> void:
	advance(delta)


func advance(delta: float) -> void:
	_time += delta
	# Pass reduced_motion false so a stored trauma value still decays instead of
	# being wiped. add_trauma already refuses new trauma while motion is reduced.
	trauma = JuiceCurves.decay_trauma(trauma, delta, false)
	_zoom_kick = maxf(0.0, _zoom_kick - delta * ZOOM_DECAY_PER_SECOND)
	if _is_reduced_motion():
		_zoom_kick = 0.0
	var suppress := _is_reduced_motion() or Settings.shake_scale() <= 0.0
	if suppress:
		_zoom_kick = 0.0
	var sample := JuiceCurves.shake_offset(trauma, _time, _noise.seed, suppress)
	var nx := sample.x / JuiceCurves.MAX_SHAKE_AMPLITUDE
	var ny := sample.y / JuiceCurves.MAX_SHAKE_AMPLITUDE
	offset = base_offset + Vector2(max_offset.x * nx, max_offset.y * ny)
	rotation = deg_to_rad(max_roll_deg) * nx
	zoom = Vector2.ONE * (base_zoom + _zoom_kick)
