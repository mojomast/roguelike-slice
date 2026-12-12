extends GutTest
## VFX-L3: the cosmetic heartbeat pulse for the blood level. It shares the
## GoreSystem gate, scales with gore intensity, and follows the boss health
## signal for its tempo. Everything here is driven by hand, never by gameplay.

const TMP_PATH := "user://test_heartbeat_pulse_settings.cfg"

var _settings: Settings
var _old_path: String
var _old_intensity: int
var _old_reduced: bool
var _old_tint: VfxTintProfile
var _pulse: HeartbeatPulse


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


func _add_pulse() -> HeartbeatPulse:
	if _pulse == null or not is_instance_valid(_pulse):
		_pulse = add_child_autofree(HeartbeatPulse.new()) as HeartbeatPulse
		_pulse.set_process(false)
	return _pulse


func test_pulse_is_off_outside_the_blood_level() -> void:
	_settings.gore_intensity = 3
	LevelLibrary.reset()
	VFX.use_tint(VfxTintProfile.new())
	assert_false(GoreSystem.active(), "a level without the blood role closes the gate")

	var pulse := _add_pulse()
	pulse.advance(0.5)
	assert_almost_eq(pulse.intensity(), 0.0, 0.0001, "no heartbeat tint outside the blood level")
	assert_false(pulse.is_showing(), "the full-screen rect stays hidden")


func test_pulse_beats_faster_when_the_boss_is_low() -> void:
	_open_gate()
	var pulse := _add_pulse()

	EventBus.boss_spawned.emit("test_boss")
	EventBus.boss_health_changed.emit(1.0)
	assert_almost_eq(pulse.bpm(), HeartbeatPulse.BASE_BPM, 0.01, "full boss health is the resting tempo")
	var slow_period := pulse.beat_period()
	var slow_start := pulse.beats()
	pulse.advance(2.0)
	var slow_beats := pulse.beats() - slow_start

	EventBus.boss_health_changed.emit(0.0)
	assert_almost_eq(pulse.bpm(), HeartbeatPulse.MAX_BPM, 1.0, "low boss health raises the tempo")
	var fast_period := pulse.beat_period()
	var fast_start := pulse.beats()
	pulse.advance(2.0)
	var fast_beats := pulse.beats() - fast_start

	assert_lt(fast_period, slow_period, "a low boss has a shorter beat period")
	assert_gt(fast_beats, slow_beats * 1.5, "the pulse completes more beats in the same time")

	EventBus.boss_defeated.emit("test_boss", Vector2.ZERO)
	assert_almost_eq(pulse.bpm(), HeartbeatPulse.BASE_BPM, 0.01, "boss defeat returns to rest")

	EventBus.boss_spawned.emit("test_boss")
	EventBus.boss_health_changed.emit(0.0)
	EventBus.level_changed.emit(&"level_3", "Blood")
	assert_almost_eq(pulse.bpm(), HeartbeatPulse.BASE_BPM, 0.01, "level change returns to rest")


func test_reduced_motion_flattens_the_pulse() -> void:
	_open_gate()
	_settings.reduced_motion_enabled = true
	var pulse := _add_pulse()

	assert_almost_eq(pulse.pulse_amplitude(), 0.0, 0.0001, "reduced motion disables the throb")
	var samples: Array[float] = []
	for i in 40:
		pulse.advance(0.03)
		samples.append(pulse.intensity())

	var first := samples[0]
	assert_gt(first, 0.0, "reduced motion keeps a faint static tint")
	for value in samples:
		assert_almost_eq(value, first, 0.0001, "the tint does not pulse under reduced motion")
