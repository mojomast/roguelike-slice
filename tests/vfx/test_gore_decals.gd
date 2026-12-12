extends GutTest
## GORE-2: decals, ceiling drips and the damage vignette all share the
## GoreSystem gate. Purely visual; everything here is driven by hand.

const TMP_PATH := "user://test_gore_decals_settings.cfg"

var _settings: Settings
var _old_path: String
var _old_intensity: int
var _old_reduced: bool
var _old_tint: VfxTintProfile
var _gore: GoreSystem


func before_each() -> void:
	_settings = Settings.instance()
	_old_path = _settings.path
	_old_intensity = _settings.gore_intensity
	_old_reduced = _settings.reduced_motion_enabled
	_old_tint = VfxBus.tint
	_settings.path = TMP_PATH
	LevelLibrary.reset()


func after_each() -> void:
	_settings.gore_intensity = _old_intensity
	_settings.reduced_motion_enabled = _old_reduced
	_settings.path = _old_path
	LevelLibrary.reset()
	VFX.use_tint(_old_tint)
	if FileAccess.file_exists(TMP_PATH):
		DirAccess.remove_absolute(TMP_PATH)


func _blood_tint() -> VfxTintProfile:
	var tint := VfxTintProfile.new()
	tint.id = &"test_blood"
	tint.color_roles = {
		&"blood": Color(0.7, 0.03, 0.04, 1.0),
		&"blood_dark": Color(0.32, 0.015, 0.02, 1.0),
	}
	return tint


func _open_gate() -> void:
	_settings.gore_intensity = 3
	LevelLibrary.reset()
	VFX.use_tint(_blood_tint())


func _add_gore() -> GoreSystem:
	if _gore == null or not is_instance_valid(_gore):
		_gore = add_child_autofree(GoreSystem.new()) as GoreSystem
	return _gore


func test_decals_persist_then_fade() -> void:
	_open_gate()
	var decals := add_child_autofree(GoreDecals.new()) as GoreDecals
	assert_eq(decals.live_count(), 0, "starts empty")

	decals.spawn_decal(Vector2(1000, 600))
	assert_eq(decals.live_count(), 1, "a splat is born")
	decals.advance(1.0)
	assert_eq(decals.live_count(), 1, "decals persist for seconds")
	assert_gt(decals.decal_alpha(0), 0.0, "a one second decal is still visible")

	decals.advance(GoreDecals.MAX_LIFE + 0.5)
	assert_eq(decals.live_count(), 0, "decals fade out within their lifetime")


func test_decal_budget_is_capped() -> void:
	_open_gate()
	var decals := add_child_autofree(GoreDecals.new()) as GoreDecals
	assert_eq(decals.decal_cap(), GoreDecals.MAX_DECALS, "full intensity uses the whole pool")

	for i in 100:
		decals.spawn_decal(Vector2(200.0 + float(i % 20) * 40.0, 600))
	assert_eq(decals.live_count(), decals.decal_cap(), "the pool never grows past its cap")
	assert_lte(decals.live_count(), GoreDecals.MAX_DECALS)

	_settings.gore_intensity = 1
	decals.advance(1.0 / 60.0)
	var low_cap := int(floor(float(GoreDecals.MAX_DECALS) * 0.25))
	assert_eq(decals.decal_cap(), low_cap, "the cap scales with gore intensity")
	assert_eq(decals.live_count(), low_cap, "over-cap decals are dropped oldest-first")


func test_drips_fall_from_ceiling_only_on_blood_level() -> void:
	_settings.gore_intensity = 3
	LevelLibrary.reset()
	VFX.use_tint(VfxTintProfile.new())
	var drips := add_child_autofree(GoreDrips.new()) as GoreDrips
	var gore := _add_gore()

	drips.advance(3.0)
	assert_eq(drips.live_count(), 0, "no ceiling drips without the blood role")

	_open_gate()
	drips.spawn_drop()
	assert_eq(drips.live_count(), 1, "the blood level forms a ceiling drop")
	var start_y := drips.drop_y(0)
	drips.advance(1.0)
	assert_gt(drips.drop_y(0), start_y, "the drop stretches and falls")

	for i in 600:
		drips.advance(1.0 / 60.0)
		if drips.splash_count() > 0:
			break
	assert_gt(drips.splash_count(), 0, "drops splash at the bottom")
	assert_gt(gore.particles.live_particles(), 0, "splash droplets come from GoreSystem particles")


func test_vignette_pulses_on_player_damage() -> void:
	_open_gate()
	var vignette := add_child_autofree(GoreVignette.new()) as GoreVignette
	assert_almost_eq(vignette.intensity(), 0.0, 0.0001, "starts clear")

	EventBus.shield_hit.emit(Vector2(200, 300))
	var peak := vignette.intensity()
	assert_gt(peak, 0.0, "player damage pulses the vignette in")
	vignette.advance(0.2)
	assert_gt(vignette.intensity(), 0.0, "the vignette drains over time")
	vignette.advance(GoreVignette.DRAIN_TIME)
	assert_almost_eq(vignette.intensity(), 0.0, 0.001, "it is gone after about 1.2 s")

	_settings.reduced_motion_enabled = true
	vignette.reset()
	EventBus.shield_hit.emit(Vector2(200, 300))
	var reduced_peak := vignette.intensity()
	assert_gt(reduced_peak, 0.0, "reduced motion still shows a soft vignette")
	assert_lt(reduced_peak, peak, "reduced motion is softer")
	assert_almost_eq(vignette.pulse_amplitude(), 0.0, 0.0001, "reduced motion does not pulse")


func test_all_gore_layers_off_at_intensity_zero() -> void:
	LevelLibrary.reset()
	VFX.use_tint(_blood_tint())
	_settings.gore_intensity = 0
	assert_false(GoreSystem.active(), "intensity zero closes the gate even on the blood level")

	var decals := add_child_autofree(GoreDecals.new()) as GoreDecals
	var drips := add_child_autofree(GoreDrips.new()) as GoreDrips
	var vignette := add_child_autofree(GoreVignette.new()) as GoreVignette
	var gore := _add_gore()

	decals.spawn_decal(Vector2(400, 600))
	decals.spawn_edge_decals(4)
	assert_eq(decals.live_count(), 0, "no splatter decals when gore is off")

	drips.spawn_drop()
	drips.advance(5.0)
	assert_eq(drips.live_count(), 0, "no ceiling drips when gore is off")

	EventBus.shield_hit.emit(Vector2(200, 300))
	assert_almost_eq(vignette.intensity(), 0.0, 0.0001, "no vignette when gore is off")

	for i in 200:
		EventBus.enemy_destroyed.emit(&"dart", Vector2(300, 200), 10)
	assert_eq(gore.particles.live_particles(), 0, "no droplets when gore is off")
	assert_eq(gore.particles.live_gibs(), 0, "no gibs when gore is off")
