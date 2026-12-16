extends GutTest

const TMP_PATH := "user://test_blood_presentation.cfg"

var _level: LevelDef
var _old_level: LevelDef
var _old_skin: String
var _old_tint: VfxTintProfile
var _old_intensity: int
var _old_motion: bool
var _old_path: String
var _old_options: AccessibilityOptions


func before_each() -> void:
	var settings := Settings.instance()
	_old_intensity = settings.gore_intensity
	_old_motion = settings.reduced_motion_enabled
	_old_path = settings.path
	_old_level = LevelLibrary.current()
	_old_skin = SkinLibrary.current().id
	_old_tint = VfxBus.tint
	_old_options = AccessibilityOptions.live
	AccessibilityOptions.live = null
	settings.path = TMP_PATH
	settings.gore_intensity = 3
	settings.reduced_motion_enabled = false
	SkinLibrary.select(SkinLibrary.LEVEL_STYLE)
	_level = LevelLibrary.by_id(&"level_3")
	LevelLibrary.activate(_level)


func after_each() -> void:
	var settings := Settings.instance()
	settings.gore_intensity = _old_intensity
	settings.reduced_motion_enabled = _old_motion
	settings.path = _old_path
	AccessibilityOptions.live = _old_options
	SkinLibrary.select(_old_skin)
	LevelLibrary.activate(_old_level)
	VFX.use_tint(_old_tint)
	if FileAccess.file_exists(TMP_PATH):
		DirAccess.remove_absolute(TMP_PATH)


func _tracked() -> ParallaxBackdrop:
	var b := add_child_autofree(ParallaxBackdrop.new()) as ParallaxBackdrop
	b.setup(_level.stage, TrackRuntime.new(_level.track, _level.stage.scroll_speed))
	return b


func test_tracked_blood_stage_and_boss_art() -> void:
	var b := _tracked()
	assert_true(b.streamer.track.keep_tiled_backdrop)
	assert_eq(b.visible_layer_count(), 4)
	for layer in b.layers:
		var sprite := layer.get_child(0) as Sprite2D
		assert_true(sprite.texture.resource_path.begins_with(_level.art.root_dir + "/backgrounds/"))
		assert_not_null(sprite.material)
	b.show_boss_set(true, false)
	assert_eq(b.visible_boss_layer_count(), 3)
	for layer in b.boss_layers:
		var sprite := layer.get_child(0) as Sprite2D
		assert_true(sprite.texture.resource_path.begins_with(_level.art.root_dir + "/boss_bg/"))
		assert_same(sprite.material, b.streamer.terrain_chunk(0).material)
	var other := LevelLibrary.by_id(&"level_1")
	LevelLibrary.activate(other)
	b.setup(other.stage)
	for layer in b.layers:
		if layer.visible:
			assert_null((layer.get_child(0) as Sprite2D).material)


func test_live_blood_options() -> void:
	var b := _tracked()
	var mat := b.streamer.terrain_chunk(0).material as ShaderMaterial
	assert_eq(mat.get_shader_parameter(&"amount"), 1.0)
	Settings.instance().reduced_motion_enabled = true
	Settings.instance().gore_intensity = 1
	b._process(0.016)
	assert_eq(mat.get_shader_parameter(&"motion"), 0.0)
	assert_eq(mat.get_shader_parameter(&"amount"), 0.25)
	Settings.instance().gore_intensity = 0
	b._process(0.016)
	assert_eq(mat.get_shader_parameter(&"amount"), 0.0)


func test_blood_kit_and_drips_at_high() -> void:
	for key: String in ["gib_1", "gib_2", "gib_3", "gib_4", "splat_1", "splat_2", "splat_3",
			"splat_4", "drip_1", "drip_2", "blood_pool", "vignette_edge"]:
		var entry := _level.art.lookup(key)
		assert_true(String(entry.get("path", "")).begins_with(_level.art.root_dir + "/gore/"), key)
		assert_same(SkinLibrary.blood_texture(key), entry.get("texture"))
	var drips := add_child_autofree(GoreDrips.new()) as GoreDrips
	for i in 60:
		drips.advance(1.0 / 60.0)
	assert_gte(drips.live_count(), 4, "multiple drops form together at high intensity")
	assert_gt(drips.drop_y(0), 20.0, "the first drop clears the ceiling")
	Settings.instance().gore_intensity = 0
	drips.advance(1.0 / 60.0)
	assert_eq(drips.live_count(), 0)
