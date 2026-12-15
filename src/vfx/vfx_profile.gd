class_name VfxProfile
extends Resource
## Renderer profile: what the VFX library may use on a given renderer and
## how to tune glow. data/vfx/profiles/forward_plus.tres and
## compatibility.tres; picked from the active rendering method.

const DIR := "res://data/vfx/profiles"

@export var id: StringName = &"forward_plus"
## Rendering methods this profile serves (RenderingServer names).
@export var rendering_methods: PackedStringArray = PackedStringArray(["forward_plus", "mobile"])
@export var compat: bool = false
## HDR 2D is only available on Forward+/Mobile.
@export var hdr_2d: bool = true
@export var glow_threshold: float = 1.0
@export var glow_intensity: float = 0.9
@export var glow_strength: float = 1.0
@export var glow_bloom: float = 0.0
@export var glow_levels: PackedFloat32Array = PackedFloat32Array([0.0, 1.0, 0.8, 1.0, 0.6, 0.0, 0.0])
## Multiplier for colours meant to glow (bullets, beams, sparks).
@export var overbright: float = 1.8
@export var gpu_particles: bool = true
## Global particle amount scaler (uses amount_ratio, never reallocates).
@export var amount_ratio: float = 1.0
@export var max_lights: int = 8
@export var max_shockwaves: int = 4
@export var post_distortion: bool = true
@export var post_crt: bool = true
## Compatibility glow is weaker; beams get wider to compensate.
@export var beam_width_mult: float = 1.0
## WebGL shares a single thread with simulation. Avoid steady-state screen
## copies and bloom pyramids; keep local sprites and telegraphs at full size.
var web_budget := false


static func for_method(method: String, web: bool = OS.has_feature("web")) -> VfxProfile:
	var fallback: VfxProfile = null
	for res in ResourceDirectory.load_all(DIR):
		if res is VfxProfile:
			if web and res.compat:
				# Resources are cached: don't mutate the desktop fallback.
				var budget := res.duplicate() as VfxProfile
				budget.web_budget = true
				budget.post_distortion = false
				budget.max_lights = 1
				return budget
			if not web and method in res.rendering_methods:
				return res
			if res.compat:
				fallback = res
	if fallback != null:
		return fallback
	return VfxProfile.new()


static func current_method() -> String:
	return str(RenderingServer.get_current_rendering_method())
