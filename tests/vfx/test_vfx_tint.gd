extends GutTest
## A level's VfxTintProfile grades every effect and the glow.


func after_each() -> void:
	VFX.use_tint(null)


func test_tint_scales_overbright() -> void:
	var base := VfxBus.overbright()
	var t := VfxTintProfile.new()
	t.overbright_mult = 2.0
	VFX.use_tint(t)
	assert_almost_eq(VfxBus.overbright(), base * 2.0, 0.001)


func test_tint_modulates_every_effect() -> void:
	var t := VfxTintProfile.new()
	t.tint = Color(1.0, 0.5, 1.2)
	VFX.use_tint(t)
	assert_eq(VFX.modulate, Color(1.0, 0.5, 1.2))
	VFX.use_tint(null)
	assert_eq(VFX.modulate, Color.WHITE)


func test_tint_tunes_glow() -> void:
	var glow: GlowSetup = add_child_autofree(GlowSetup.new())
	var profile := VfxProfile.new()
	var t := VfxTintProfile.new()
	t.glow_intensity_mult = 2.0
	t.glow_bloom_add = 0.1
	glow.apply(profile, t)
	assert_almost_eq(glow.environment.glow_intensity, profile.glow_intensity * 2.0, 0.001)
	assert_almost_eq(glow.environment.glow_bloom, profile.glow_bloom + 0.1, 0.001)


func test_shipped_tints_load() -> void:
	var tints := ResourceDirectory.load_all("res://data/vfx/tints")
	assert_gt(tints.size(), 0)
	for t in tints:
		assert_true(t is VfxTintProfile)
