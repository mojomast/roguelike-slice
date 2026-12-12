extends GutTest
## GORE-5: boss gore for the blood level. A defeat erupts in staggered waves
## and a phase change spurts at the last seen boss position. Purely cosmetic,
## gated by GoreSystem.active() and scaled by GoreSystem.scale().

const TMP_PATH := "user://test_gore_boss_burst_settings.cfg"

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


func _open_gate() -> void:
	_settings.gore_intensity = 3
	LevelLibrary.reset()
	VFX.use_tint(_blood_tint())


func _add_gore() -> GoreSystem:
	if _gore == null or not is_instance_valid(_gore):
		_gore = add_child_autofree(GoreSystem.new()) as GoreSystem
	return _gore


func test_boss_defeat_spawns_a_huge_burst() -> void:
	_open_gate()
	var gore := _add_gore()

	EventBus.boss_defeated.emit("Test Boss", Vector2(900, 300))
	var first_wave := gore.particles.live_particles()
	assert_gt(first_wave, 0, "the defeat's first wave sprays droplets immediately")
	assert_gt(gore.particles.live_gibs(), 0, "the defeat also throws gibs")

	gore.advance(1.0)
	var after := gore.particles.live_particles()
	assert_gt(after, first_wave, "further waves keep erupting over the next second")
	assert_gte(after, GoreSystem.BOSS_DROPLETS * 4, "the eruption is several waves of droplets")
	assert_between(after, 1, gore.particles.particle_budget())
	assert_eq(gore.particles.live_gibs(), gore.particles.gib_budget(),
		"the eruption reaches the maximum gib count without exceeding it")

	var decals := gore.get_node_or_null("GoreDecals") as GoreDecals
	assert_not_null(decals, "the core node still builds a decal layer")
	assert_gt(decals.live_count(), 0, "the defeat leaves a handful of decals")


func test_boss_phase_change_spurts_blood() -> void:
	_open_gate()
	var gore := _add_gore()

	EventBus.boss_phase_changed.emit(0)
	var fallback := gore.particles.live_particles()
	assert_gt(fallback, 0, "a phase change spurts even before the boss is located")
	assert_eq(fallback, int(round(float(GoreSystem.BOSS_PHASE_DROPLETS) * GoreSystem.scale())),
		"the spurt scales with gore intensity")

	gore.particles.clear()
	EventBus.enemy_damaged.emit(&"boss", Vector2(900, 240))
	var before := gore.particles.live_particles()
	EventBus.boss_phase_changed.emit(1)
	assert_gt(gore.particles.live_particles(), before,
		"a later phase change spurts at the last boss position")


func test_boss_burst_respects_budgets_and_intensity() -> void:
	_open_gate()
	var gore := _add_gore()

	EventBus.boss_defeated.emit("Test Boss", Vector2(900, 300))
	gore.advance(1.0)
	var high_droplets := gore.particles.live_particles()
	assert_lte(high_droplets, GoreParticles.MAX_PARTICLES, "high-intensity droplets stay in budget")
	assert_lte(gore.particles.live_gibs(), GoreParticles.MAX_GIB_CAP, "high-intensity gibs stay in budget")
	assert_eq(gore.particles.live_gibs(), gore.particles.gib_budget())

	gore.particles.clear()
	_settings.gore_intensity = 1
	EventBus.boss_defeated.emit("Test Boss", Vector2(900, 300))
	gore.advance(1.0)
	var low_droplets := gore.particles.live_particles()
	assert_lt(low_droplets, high_droplets, "lower intensity scales the eruption down")
	assert_lte(low_droplets, gore.particles.particle_budget(), "low-intensity droplets stay in budget")
	assert_lte(gore.particles.live_gibs(), gore.particles.gib_budget(), "low-intensity gibs stay in budget")


func test_no_boss_gore_outside_the_blood_level() -> void:
	_settings.gore_intensity = 3
	VFX.use_tint(VfxTintProfile.new())
	LevelLibrary.reset()
	var gore := _add_gore()

	EventBus.boss_defeated.emit("Test Boss", Vector2(900, 300))
	EventBus.boss_phase_changed.emit(0)
	gore.advance(2.0)
	assert_eq(gore.particles.live_particles(), 0, "no droplets without the blood role")
	assert_eq(gore.particles.live_gibs(), 0, "no gibs without the blood role")
	var decals := gore.get_node_or_null("GoreDecals") as GoreDecals
	assert_not_null(decals)
	assert_eq(decals.live_count(), 0, "no decals without the blood role")

	VFX.use_tint(_blood_tint())
	_settings.gore_intensity = 0
	EventBus.boss_defeated.emit("Test Boss", Vector2(900, 300))
	EventBus.boss_phase_changed.emit(1)
	gore.advance(2.0)
	assert_eq(gore.particles.live_particles(), 0, "intensity zero turns boss gore off")
	assert_eq(gore.particles.live_gibs(), 0, "intensity zero turns boss gibs off")
