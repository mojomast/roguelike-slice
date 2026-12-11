extends GutTest


func test_builds_four_layers_with_rising_speeds() -> void:
	var b: ParallaxBackdrop = add_child_autofree(ParallaxBackdrop.new())
	b.setup(preload("res://data/stages/stage_1.tres"))
	assert_eq(b.layers.size(), ParallaxBackdrop.LAYERS)
	for i in range(1, b.layers.size()):
		assert_lt(b.layers[i].autoscroll.x, b.layers[i - 1].autoscroll.x, "nearer layers scroll faster")
	assert_eq(b.layers[3].z_index, ParallaxBackdrop.FRONT_Z, "foreground strip in front of ships")
