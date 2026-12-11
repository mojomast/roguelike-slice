class_name GpuFx
extends Node
## Module boundary for the cloud-GPU feature "Neon Overdrive"
## (full-screen post-processing + GPU particles at scale, verified by a
## seeded render capture). See ARCHITECTURE.md > "Cloud GPU feature".
##
## This base class is the interface and the shipped stub. It wires EventBus
## to the virtual hooks below and reports honestly that nothing is
## implemented. It renders nothing. The GPU session subclasses it
## (src/gpu_fx/neon_overdrive.gd), overrides the hooks, and points
## gpu_fx.tscn at the subclass. Gameplay never depends on this module.

enum Quality { OFF, LOW, HIGH, ULTRA }

const REQUIRED_RENDERING_METHOD := "forward_plus"

var quality: Quality = Quality.OFF


func _ready() -> void:
	EventBus.food_eaten.connect(func(cell: Vector2i, _ch: int, _m: int, _p: int, combo: int, golden: bool) -> void:
		if is_active():
			burst(GridMetrics.cell_center(cell), Palette.GOLD if golden else Palette.FOOD, 400 + combo * 300)
			set_intensity(minf(1.0, combo * 0.2)))
	EventBus.explosion.connect(func(cell: Vector2i, radius: int) -> void:
		if is_active():
			shockwave(GridMetrics.cell_center(cell), 0.5 + radius * 0.25))
	EventBus.snake_died.connect(func(cell: Vector2i, _r: String) -> void:
		if is_active():
			shockwave(GridMetrics.cell_center(cell), 1.0))
	EventBus.round_started.connect(func(_i: int, _n: int, _t: int, _l: float) -> void:
		if is_active():
			set_intensity(0.0))


# --- Interface: override in the GPU implementation --------------------------

## True once a real implementation exists in this build.
func is_implemented() -> bool:
	return false


func set_quality(q: Quality) -> void:
	quality = q


## Screen-space distortion ring centred on a viewport position. 0..1.
func shockwave(_viewport_pos: Vector2, _strength: float) -> void:
	pass


## GPU particle burst; count is a request the implementation may scale by quality.
func burst(_viewport_pos: Vector2, _color: Color, _count: int) -> void:
	pass


## Global post-FX drive (chromatic aberration, bloom boost), 0..1.
func set_intensity(_value: float) -> void:
	pass


# --- Shared, real helpers ---------------------------------------------------

func is_active() -> bool:
	return is_implemented() and quality != Quality.OFF and renderer_supported()


static func renderer_supported() -> bool:
	return RenderingServer.get_current_rendering_method() == REQUIRED_RENDERING_METHOD


func get_status() -> Dictionary:
	var reason := ""
	if not is_implemented():
		reason = "not implemented: built in the cloud GPU session (ARCHITECTURE.md)"
	elif not renderer_supported():
		reason = "needs %s renderer" % REQUIRED_RENDERING_METHOD
	elif quality == Quality.OFF:
		reason = "quality is OFF"
	return {
		"implemented": is_implemented(),
		"active": is_active(),
		"quality": Quality.keys()[quality],
		"rendering_method": RenderingServer.get_current_rendering_method(),
		"adapter": RenderingServer.get_video_adapter_name(),
		"reason": reason,
	}
