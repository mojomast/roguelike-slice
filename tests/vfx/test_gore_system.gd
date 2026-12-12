extends GutTest
## GORE-1: the shared gore gate, the blood store budgets and the F9 overlay
## reporting. Gore is cosmetic and follows the active level's tint.

const TMP_PATH := "user://test_gore_system_settings.cfg"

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


func test_gore_intensity_setting_defaults_high_and_persists() -> void:
	if FileAccess.file_exists(TMP_PATH):
		DirAccess.remove_absolute(TMP_PATH)
	var fresh := Settings.new()
	fresh.path = TMP_PATH
	assert_eq(fresh.load(), ERR_FILE_NOT_FOUND, "missing file keeps defaults")
	assert_eq(fresh.gore_intensity, 3, "gore defaults to high")
	assert_eq(fresh.gore_intensity, Settings.DEFAULT_GORE_INTENSITY)

	var changed := [0]
	fresh.changed.connect(func() -> void: changed[0] = int(changed[0]) + 1)
	fresh.gore_intensity = 1
	assert_eq(int(changed[0]), 1, "changing gore_intensity emits changed")
	assert_eq(fresh.gore_intensity, 1)
	fresh.gore_intensity = 9
	assert_eq(fresh.gore_intensity, Settings.GORE_MAX, "out-of-range values clamp to high")
	assert_eq(fresh.save(), OK)

	var loaded := Settings.new()
	loaded.path = TMP_PATH
	assert_eq(loaded.load(), OK)
	assert_eq(loaded.gore_intensity, Settings.GORE_MAX, "gore intensity round-trips to disk")


func test_gore_inactive_without_blood_role() -> void:
	_settings.gore_intensity = 3
	VFX.use_tint(VfxTintProfile.new())
	LevelLibrary.reset()
	assert_false(GoreSystem.active(), "level without the blood role keeps gore off")
	assert_almost_eq(GoreSystem.scale(), 0.0, 0.0001, "inactive gore has zero scale")

	var gore := _add_gore()
	EventBus.enemy_damaged.emit(&"dart", Vector2(400, 200))
	EventBus.enemy_destroyed.emit(&"dart", Vector2(400, 200), 10)
	EventBus.shield_hit.emit(Vector2(200, 200))
	assert_eq(gore.particles.live_particles(), 0, "no droplets without the blood role")
	assert_eq(gore.particles.live_gibs(), 0, "no gibs without the blood role")


func test_gore_active_on_blood_level() -> void:
	_settings.gore_intensity = 3
	var level := LevelDef.new()
	level.id = &"level_3"
	level.vfx_tint = _blood_tint()
	LevelLibrary.activate(level)
	assert_true(GoreSystem.active(), "the blood level's tint opens the gate")
	assert_almost_eq(GoreSystem.scale(), 1.0, 0.0001, "high intensity is full scale")


func test_gore_scale_follows_intensity() -> void:
	VFX.use_tint(_blood_tint())
	var gore := _add_gore()
	var expected: Array[float] = [0.0, 0.25, 0.6, 1.0]
	for intensity in 4:
		_settings.gore_intensity = intensity
		assert_almost_eq(GoreSystem.scale(), expected[intensity], 0.0001,
			"intensity %d scales gore counts" % intensity)
		assert_eq(GoreSystem.active(), intensity > 0)
		if intensity > 0:
			assert_eq(gore.particles.particle_budget(),
				int(floor(float(GoreParticles.MAX_PARTICLES) * expected[intensity])))
			assert_eq(gore.particles.gib_budget(),
				int(floor(float(GoreParticles.MAX_GIB_CAP) * expected[intensity])))


func test_enemy_hit_and_death_spawn_blood_within_budget() -> void:
	_settings.gore_intensity = 3
	VFX.use_tint(_blood_tint())
	var gore := _add_gore()

	EventBus.enemy_damaged.emit(&"dart", Vector2(400, 200))
	var after_hit := gore.particles.live_particles()
	assert_gt(after_hit, 0, "an enemy hit sprays droplets")
	assert_eq(gore.particles.live_gibs(), 0, "a hit alone drops no gibs")

	EventBus.enemy_destroyed.emit(&"dart", Vector2(420, 200), 10)
	assert_gt(gore.particles.live_particles(), after_hit, "death adds a bigger burst")
	assert_between(gore.particles.live_gibs(), GoreSystem.DEATH_GIB_MIN, GoreSystem.DEATH_GIB_MAX)

	var before_player := gore.particles.live_particles()
	EventBus.shield_hit.emit(Vector2(200, 200))
	assert_gt(gore.particles.live_particles(), before_player, "player damage bursts at the ship")

	for i in 400:
		EventBus.enemy_destroyed.emit(&"dart", Vector2(300, 200), 10)
	assert_lte(gore.particles.live_particles(), GoreParticles.MAX_PARTICLES,
		"droplets stay inside the hard budget")
	assert_lte(gore.particles.live_gibs(), GoreParticles.MAX_GIB_CAP,
		"gibs stay inside the hard budget")


func test_overlay_reports_gore_particles() -> void:
	_settings.gore_intensity = 3
	VFX.use_tint(_blood_tint())
	var gore := _add_gore()
	EventBus.enemy_destroyed.emit(&"dart", Vector2(420, 200), 10)

	var bus: VfxBus = add_child_autofree(VfxBus.new())
	var overlay: VfxOverlay = add_child_autofree(VfxOverlay.new())
	overlay.vfx_bus = bus
	overlay.refresh()
	var snap: Dictionary = overlay.snapshot()
	var gore_stats: Dictionary = snap["gore"]
	assert_true(bool(gore_stats["available"]), "overlay sees the GoreSystem")
	assert_eq(int(gore_stats["particles"]), gore.particles.live_particles())
	assert_eq(int(gore_stats["gibs"]), gore.particles.live_gibs())
	assert_eq(int(snap["live_gore_particles"]), gore.particles.live_particles())
	assert_eq(int(snap["live_gore_gibs"]), gore.particles.live_gibs())
	assert_gte(int(snap["live_particles"]),
		gore.particles.live_particles() + gore.particles.live_gibs(),
		"gore is counted in the overlay particle total")
	assert_string_contains(overlay.formatted_text(), "Gore")
