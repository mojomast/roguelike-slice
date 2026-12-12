extends GutTest
## WIRE-8: the in-game HUD carries a BloodMeter fed by the run's GoreStats
## tally. It stays hidden on bloodless levels and appears once blood spills.

const TMP_PATH := "user://test_hud_blood_meter_settings.cfg"

var _settings: Settings
var _old_path: String
var _old_intensity: int
var _old_tint: VfxTintProfile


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


func _hud() -> Hud:
	return add_child_autofree(Hud.new())


func _open_blood_level() -> void:
	_settings.gore_intensity = 3
	LevelLibrary.activate(LevelLibrary.by_id(&"level_3"))


func test_hud_has_a_blood_meter_child() -> void:
	var hud := _hud()
	var meter := hud.get_node_or_null("BloodMeter")
	assert_not_null(meter, "the HUD adds a BloodMeter child")
	assert_true(meter is BloodMeter)
	assert_eq(meter.get_parent(), hud, "the meter hangs directly off the HUD")


func test_blood_meter_stays_hidden_without_blood() -> void:
	LevelLibrary.activate(LevelLibrary.by_id(&"level_1"))
	assert_false(GoreSystem.active(), "level_1 has no blood role")
	var hud := _hud()
	var meter: BloodMeter = hud.get_node("BloodMeter")
	assert_false(meter.visible, "the meter starts hidden")
	EventBus.enemy_destroyed.emit(&"dart", Vector2(400, 200), 10)
	assert_false(meter.visible, "kills on a bloodless level keep the meter hidden")
	LevelLibrary.activate(LevelLibrary.by_id(&"level_2"))
	EventBus.enemy_destroyed.emit(&"dart", Vector2(400, 200), 10)
	assert_false(meter.visible, "level_2 spills no blood either")


func test_blood_meter_shows_after_blood_is_spilled() -> void:
	_open_blood_level()
	assert_true(GoreSystem.active(), "the blood level opens the gore gate")
	var hud := _hud()
	var meter: BloodMeter = hud.get_node("BloodMeter")
	assert_false(meter.visible, "nothing spilled yet")
	EventBus.enemy_destroyed.emit(&"dart", Vector2(400, 200), 10)
	assert_true(meter.visible, "the meter appears once blood is spilled")
	assert_gt(meter.fill(), 0.0, "the meter shows the spilled litres")
	EventBus.run_started.emit(4242)
	assert_false(meter.visible, "a fresh run hides the meter again")
