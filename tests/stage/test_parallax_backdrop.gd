extends GutTest

const STAGE := preload("res://data/stages/stage_1.tres")
const DIR := "user://test_backdrop_art"


func before_each() -> void:
	LevelLibrary.reset()


func after_all() -> void:
	for f in DirAccess.get_files_at(DIR):
		DirAccess.remove_absolute(DIR + "/" + f)
	DirAccess.remove_absolute(DIR)
	LevelLibrary.reset()


func _level(layer_keys: Array) -> LevelDef:
	var level := LevelDef.new()
	level.id = &"test_backdrop_level"
	level.stage = STAGE
	level.art = SkinDef.new()
	level.art.id = "test_backdrop_art"
	level.art.search_dirs = PackedStringArray([DIR])
	for i in layer_keys.size():
		var d := BackgroundLayerDef.new()
		d.key = layer_keys[i]
		d.placeholder = "bg_layer_%d" % i
		d.speed = 10.0 * (i + 1)
		level.backgrounds.append(d)
	return level


func test_builds_four_layers_with_rising_speeds() -> void:
	var b: ParallaxBackdrop = add_child_autofree(ParallaxBackdrop.new())
	b.setup(STAGE)
	assert_eq(b.layers.size(), 4)
	for i in range(1, b.layers.size()):
		assert_lt(b.layers[i].autoscroll.x, b.layers[i - 1].autoscroll.x, "nearer layers scroll faster")
	assert_eq(b.layers[3].z_index, ParallaxBackdrop.FRONT_Z, "foreground strip in front of ships")


func test_level_backgrounds_replace_stage_layers() -> void:
	var b: ParallaxBackdrop = add_child_autofree(ParallaxBackdrop.new())
	b.setup(STAGE)
	LevelLibrary.activate(_level(["test_far", "test_mid", "test_near"]))
	assert_eq(b.layer_defs().size(), 3)
	assert_eq(b.visible_layer_count(), 3, "no art yet: every layer uses its placeholder")
	assert_eq(b.layers[2].autoscroll.x, -30.0)


func test_art_and_placeholders_never_mix() -> void:
	DirAccess.make_dir_recursive_absolute(DIR)
	var img := Image.create(64, 36, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.2, 0.1, 0.4, 1.0))
	img.save_png(DIR + "/test_far.png")
	img.save_png(DIR + "/test_mid.png")
	var b: ParallaxBackdrop = add_child_autofree(ParallaxBackdrop.new())
	b.setup(STAGE)
	LevelLibrary.activate(_level(["test_far", "test_mid", "test_near"]))
	assert_eq(b.visible_layer_count(), 2, "the layer without art is hidden, not placeholdered")
	assert_eq(b.layers[0].get_child(0).texture.get_width(), 64)
