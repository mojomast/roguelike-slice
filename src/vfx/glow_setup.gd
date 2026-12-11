class_name GlowSetup
extends WorldEnvironment
## HDR 2D glow: Background = Canvas, glow on, threshold from the renderer
## profile. Layers above canvas_max_layer (the HUD) do not glow. Anything
## drawn brighter than the threshold (modulate > 1) blooms.

const CANVAS_MAX_LAYER := 1


func _ready() -> void:
	if environment == null:
		apply(VfxBus.profile if VfxBus.profile else VfxProfile.for_method(VfxProfile.current_method()))


func apply(profile: VfxProfile) -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_CANVAS
	env.background_canvas_max_layer = CANVAS_MAX_LAYER
	env.glow_enabled = true
	env.glow_hdr_threshold = profile.glow_threshold
	env.glow_intensity = profile.glow_intensity
	env.glow_strength = profile.glow_strength
	env.glow_bloom = profile.glow_bloom
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	for i in mini(profile.glow_levels.size(), 7):
		env.set_glow_level(i, profile.glow_levels[i])
	environment = env
	get_viewport().use_hdr_2d = profile.hdr_2d
