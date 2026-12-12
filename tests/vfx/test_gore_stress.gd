extends GutTest
## GORE-4: performance guard for the blood level gore. Drives a cosmetic kill
## storm through the existing EventBus hooks and checks the hard budgets, the
## intensity scaling, level-change clearing and the F9 overlay reporting.
## Test-only: no production code is exercised beyond its public API.

const TMP_PATH := "user://test_gore_stress_settings.cfg"

const STORM_DEATHS := 200
const STORM_HITS := 1000
const STORM_STEPS := 10
const STEP_SECONDS := 1.0 / 60.0
## Generous per-step bound so a loaded CI box stays green; a real regression is
## orders of magnitude larger than this.
const STEP_BUDGET_USEC := 250000

const HITS_PER_STEP := STORM_HITS / STORM_STEPS
const DEATHS_PER_STEP := STORM_DEATHS / STORM_STEPS

var _settings: Settings
var _old_path: String
var _old_intensity: int
var _old_tint: VfxTintProfile
var _gore: GoreSystem


func before_each() -> void:
	_settings = Settings.instance()
	_old_path = _settings.path
	_old_intensity = _settings.gore_intensity
	_old_tint = VfxBus.tint
	_settings.path = TMP_PATH
	LevelLibrary.reset()


func after_each() -> void:
	_settings.gore_intensity = _old_intensity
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


func _add_gore() -> GoreSystem:
	if _gore == null or not is_instance_valid(_gore):
		_gore = add_child_autofree(GoreSystem.new())
	return _gore


func _storm_position(index: int) -> Vector2:
	return Vector2(120.0 + float(index % 40) * 18.0, 180.0 + float(index % 7) * 24.0)


func test_gore_budget_holds_under_a_kill_storm() -> void:
	_settings.gore_intensity = 3
	VFX.use_tint(_blood_tint())
	var gore := _add_gore()
	gore.particles.clear()

	var max_step_usec := 0
	for step in STORM_STEPS:
		for i in HITS_PER_STEP:
			EventBus.enemy_damaged.emit(&"dart", _storm_position(step * HITS_PER_STEP + i))
		for i in DEATHS_PER_STEP:
			EventBus.enemy_destroyed.emit(&"dart",
				_storm_position(step * DEATHS_PER_STEP + i), 10)

		var started := Time.get_ticks_usec()
		gore.particles.advance(STEP_SECONDS)
		max_step_usec = maxi(max_step_usec, Time.get_ticks_usec() - started)

		assert_lte(gore.particles.live_particles(), gore.particles.particle_budget(),
			"droplets stay inside the intensity-scaled budget after step %d" % step)
		assert_lte(gore.particles.live_gibs(), gore.particles.gib_budget(),
			"gibs stay inside the intensity-scaled budget after step %d" % step)
		assert_lte(gore.particles.live_particles(), GoreParticles.MAX_PARTICLES,
			"droplets never pass the hard cap")
		assert_lte(gore.particles.live_gibs(), GoreParticles.MAX_GIB_CAP,
			"gibs never pass the hard cap")

	assert_gt(gore.particles.live_particles(), 0, "the storm leaves live droplets")
	assert_gt(gore.particles.live_gibs(), 0, "the storm leaves live gibs")
	assert_lte(max_step_usec, STEP_BUDGET_USEC,
		"one advance() step stays fast under a kill storm (max %d usec)" % max_step_usec)


func test_gore_scales_down_at_low_intensity() -> void:
	VFX.use_tint(_blood_tint())
	var gore := _add_gore()

	_settings.gore_intensity = 3
	gore.particles.clear()
	EventBus.enemy_destroyed.emit(&"dart", Vector2(400, 200), 10)
	var high_droplets := gore.particles.live_particles()
	var high_budget := gore.particles.particle_budget()

	_settings.gore_intensity = 1
	gore.particles.clear()
	EventBus.enemy_destroyed.emit(&"dart", Vector2(400, 200), 10)
	var low_droplets := gore.particles.live_particles()
	var low_budget := gore.particles.particle_budget()

	assert_eq(high_droplets, GoreSystem.DEATH_DROPLETS, "high intensity spawns the full burst")
	assert_gt(low_droplets, 0, "low intensity still spawns a small burst")
	assert_almost_eq(float(low_droplets) / float(high_droplets), 0.25, 0.05,
		"low intensity spawns about a quarter of the high-intensity droplets")
	assert_almost_eq(float(low_budget) / float(high_budget), 0.25, 0.01,
		"the droplet budget scales to a quarter at low intensity")


func test_gore_clears_on_level_change() -> void:
	_settings.gore_intensity = 3
	VFX.use_tint(_blood_tint())
	var gore := _add_gore()
	gore.particles.clear()

	for i in 20:
		EventBus.enemy_destroyed.emit(&"dart", _storm_position(i), 10)
	gore.particles.advance(STEP_SECONDS)
	assert_gt(gore.particles.live_particles(), 0, "blood is live before the level change")
	assert_gt(gore.particles.live_gibs(), 0, "gibs are live before the level change")

	EventBus.level_changed.emit(&"level_1", "Level 1")
	assert_eq(gore.particles.live_particles(), 0, "level change clears every droplet")
	assert_eq(gore.particles.live_gibs(), 0, "level change clears every gib")


func test_overlay_gore_line_reports_counts() -> void:
	_settings.gore_intensity = 3
	VFX.use_tint(_blood_tint())
	var gore := _add_gore()
	gore.particles.clear()
	EventBus.enemy_destroyed.emit(&"dart", Vector2(420, 200), 10)

	var bus: VfxBus = add_child_autofree(VfxBus.new())
	var overlay: VfxOverlay = add_child_autofree(VfxOverlay.new())
	overlay.vfx_bus = bus
	overlay.refresh()

	var snap: Dictionary = overlay.snapshot()
	var gore_stats: Dictionary = snap["gore"]
	assert_true(bool(gore_stats["available"]), "overlay sees the GoreSystem")
	assert_eq(int(gore_stats["particles"]), gore.particles.live_particles(),
		"overlay reports live droplets")
	assert_eq(int(gore_stats["gibs"]), gore.particles.live_gibs(),
		"overlay reports live gibs")
	assert_eq(int(snap["live_gore_particles"]), gore.particles.live_particles(),
		"top-level droplet count matches the store")
	assert_eq(int(snap["live_gore_gibs"]), gore.particles.live_gibs(),
		"top-level gib count matches the store")

	var text := overlay.formatted_text()
	assert_string_contains(text, "Gore", "the F9 overlay prints a Gore line")
	assert_string_contains(text, str(gore.particles.live_particles()),
		"the Gore line shows the live droplet count")
