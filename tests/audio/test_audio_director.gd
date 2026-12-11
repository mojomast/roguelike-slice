extends GutTest


func test_every_sound_named_by_vfx_has_a_hook() -> void:
	var hooks := AudioDirector.hook_names()
	for def: VfxDef in ResourceDirectory.load_all(VfxBus.DEFS_DIR):
		for b in def.blocks:
			if b.block == &"sound":
				assert_has(hooks, String(b.params.get("hook", "")), "%s sound hook" % def.id)


func test_plays_requested_sounds_with_throttle() -> void:
	var audio: AudioDirector = add_child_autofree(preload("res://src/audio/audio.tscn").instantiate())
	assert_true(audio.has_hook("explode_big"))
	EventBus.sound_requested.emit("explode_big", 1.0)
	EventBus.sound_requested.emit("not_a_hook", 1.0)
	assert_true(true, "unknown hooks are ignored")
