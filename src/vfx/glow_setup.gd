class_name GlowSetup
extends WorldEnvironment
## HDR 2D glow: Background = Canvas, glow on, threshold from the renderer
## profile, tuned by the active level's VfxTintProfile. Layers above
## canvas_max_layer (the HUD) do not glow. Anything drawn brighter than the
## threshold (modulate > 1) blooms.

const CANVAS_MAX_LAYER := 1


func _ready() -> void:
	if environment == null:
		apply(_profile(), VfxBus.tint)
	EventBus.level_changed.connect(func(_id: StringName, _n: String) -> void: apply(_profile(), VfxBus.tint))


func _profile() -> VfxProfile:
	return VfxBus.profile if VfxBus.profile else VfxProfile.for_method(VfxProfile.current_method())


func apply(profile: VfxProfile, tint: VfxTintProfile = null) -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_CANVAS
	env.background_canvas_max_layer = CANVAS_MAX_LAYER
	env.glow_enabled = not profile.web_budget
	env.glow_hdr_threshold = profile.glow_threshold
	env.glow_intensity = profile.glow_intensity * (tint.glow_intensity_mult if tint else 1.0)
	env.glow_strength = profile.glow_strength * (tint.glow_strength_mult if tint else 1.0)
	env.glow_bloom = profile.glow_bloom + (tint.glow_bloom_add if tint else 0.0)
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	for i in mini(profile.glow_levels.size(), 7):
		env.set_glow_level(i, profile.glow_levels[i])
	environment = env
	get_viewport().use_hdr_2d = profile.hdr_2d
