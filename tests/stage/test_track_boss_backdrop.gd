extends GutTest
## TRK-1: boss backdrops on tracked levels. LevelDef.boss_backgrounds fades
## in over the streamed track on the boss warning and disappears with the
## sector; tiled levels keep the old crossfade.

const STAGE := preload("res://data/stages/stage_1.tres")
const TRACK := preload("res://data/levels/tracks/level_3_track.tres")
const MISSING_ART := "res://assets/level3/_missing_trk1_art"


func before_each() -> void:
	LevelLibrary.reset()
	SkinLibrary.select(SkinLibrary.LEVEL_STYLE)


func after_each() -> void:
	LevelLibrary.reset()
	SkinLibrary.select(SkinLibrary.LEVEL_STYLE)


func _backgrounds(prefix: String, count: int) -> Array[BackgroundLayerDef]:
	var out: Array[BackgroundLayerDef] = []
	for i in count:
		var d := BackgroundLayerDef.new()
		d.key = "%s_%d" % [prefix, i]
		d.placeholder = "bg_layer_%d" % i
		d.speed = 8.0 * (i + 1)
		out.append(d)
	return out


func _level() -> LevelDef:
	var level := LevelDef.new()
	level.id = &"test_track_boss_level"
	level.stage = STAGE
	level.art = SkinDef.new()
	level.art.id = "test_track_boss_art"
	level.art.root_dir = MISSING_ART
	level.backgrounds = _backgrounds("test_bg", 3)
	level.boss_backgrounds = _backgrounds("test_boss_bg", 3)
	return level


func _tracked() -> ParallaxBackdrop:
	var b: ParallaxBackdrop = add_child_autofree(ParallaxBackdrop.new())
	b.setup(STAGE, TrackRuntime.new(TRACK, 90.0))
	return b


func test_tracked_level_shows_boss_backdrop_on_warning() -> void:
	var b := _tracked()
	LevelLibrary.activate(_level())
	assert_true(b.is_tracked(), "the level plays a streamed track")
	assert_eq(b.visible_boss_layer_count(), 0, "nothing overlays the track before the boss")

	EventBus.boss_warning.emit("Core Warden")

	assert_true(b.boss_set)
	assert_eq(b.boss_layers.size(), 3, "one overlay layer per boss_backgrounds entry")
	assert_eq(b.visible_boss_layer_count(), 3)
	for px: Parallax2D in b.boss_layers:
		assert_gt(px.z_index, TrackStreamer.LAYER_Z, "over the track's parallax layers")
		assert_lt(px.z_index, TrackStreamer.TERRAIN_Z, "under the terrain and gameplay")
		assert_lt(px.autoscroll.x, 0.0, "autoscroll follows the layer's speed")


func test_boss_backdrop_hides_on_next_sector() -> void:
	var b := _tracked()
	LevelLibrary.activate(_level())
	EventBus.boss_warning.emit("Core Warden")
	assert_eq(b.visible_boss_layer_count(), 3)

	EventBus.sector_started.emit(1, 3, "Artery Tunnel")

	assert_false(b.boss_set)
	assert_eq(b.visible_boss_layer_count(), 0, "the next sector clears the overlay")

	EventBus.boss_warning.emit("Core Warden")
	assert_eq(b.visible_boss_layer_count(), 3)
	LevelLibrary.activate(_level())
	assert_eq(b.visible_boss_layer_count(), 0, "a level change also clears the overlay")


func test_untracked_levels_unchanged() -> void:
	var b: ParallaxBackdrop = add_child_autofree(ParallaxBackdrop.new())
	b.setup(STAGE)
	var level := _level()
	LevelLibrary.activate(level)
	assert_false(b.is_tracked())
	assert_eq(b.boss_layers.size(), 0, "tiled levels never build an overlay")

	EventBus.boss_warning.emit("Core Warden")

	assert_true(b.boss_set)
	assert_eq(b.layer_defs(), level.boss_backgrounds, "tiled levels still swap layer lists")
	assert_eq(b.layers.size(), 3)
	assert_eq(b.visible_layer_count(), 3)
	assert_eq(b.visible_boss_layer_count(), 0)

	EventBus.sector_started.emit(1, 3, "Neon Reef")
	assert_false(b.boss_set)
	assert_eq(b.layer_defs(), level.backgrounds)


func test_level_3_boss_backdrop_keys_resolve() -> void:
	var level := LevelLibrary.by_id(&"level_3")
	assert_not_null(level)
	assert_eq(level.boss_backgrounds.size(), 3, "the blood level has three boss layers")
	assert_false(level.boss_backgrounds[0].front)
	assert_false(level.boss_backgrounds[1].front)
	assert_false(level.boss_backgrounds[2].front, "the near layer stays behind gameplay")
	assert_gt(level.boss_backgrounds[2].speed, level.boss_backgrounds[0].speed)

	LevelLibrary.activate(level)
	for d: BackgroundLayerDef in level.boss_backgrounds:
		var entry := SkinLibrary.lookup(d.key)
		assert_false(entry.is_empty(), "boss key %s resolves through blood_flesh" % d.key)
		assert_string_contains(String(entry.get("path", "")), "boss_bg",
			"boss key %s uses the boss_bg PNGs" % d.key)
