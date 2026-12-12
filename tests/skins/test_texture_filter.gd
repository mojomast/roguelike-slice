extends GutTest
## Per-art-set texture filtering (LVL-6B): SkinDef defaults to LINEAR,
## SkinnedSprite and ParallaxBackdrop apply the active art set's filter,
## and Level 2's hard-surface pixel art uses NEAREST.

const STAGE := preload("res://data/stages/stage_1.tres")
const DIR := "user://test_texture_filter_art"


func before_all() -> void:
	DirAccess.make_dir_recursive_absolute(DIR)
	var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.8, 0.2, 0.3, 1.0))
	img.save_png(DIR + "/enemy_dart.png")
	var bg := Image.create(64, 36, false, Image.FORMAT_RGBA8)
	bg.fill(Color(0.1, 0.15, 0.25, 1.0))
	bg.save_png(DIR + "/bg_layer_0.png")


func before_each() -> void:
	LevelLibrary.reset()
	SkinLibrary.rescan()
	SkinLibrary.select(SkinLibrary.LEVEL_STYLE)


func after_all() -> void:
	for f in DirAccess.get_files_at(DIR):
		DirAccess.remove_absolute(DIR + "/" + f)
	DirAccess.remove_absolute(DIR)
	LevelLibrary.reset()
	SkinLibrary.rescan()


func _skin(skin_id: String, filter: CanvasItem.TextureFilter) -> SkinDef:
	var s := SkinDef.new()
	s.id = skin_id
	s.display_name = skin_id
	s.root_dir = DIR
	s.texture_filter = filter
	return s


func _level(filter: CanvasItem.TextureFilter) -> LevelDef:
	var level := LevelDef.new()
	level.id = &"test_filter_level"
	level.stage = STAGE
	level.art = _skin("test_filter_art", filter)
	var d := BackgroundLayerDef.new()
	d.key = "bg_layer_0"
	d.placeholder = "bg_layer_0"
	d.speed = 12.0
	level.backgrounds.append(d)
	return level


func test_skin_def_defaults_to_linear() -> void:
	var skin := SkinDef.new()
	assert_eq(skin.texture_filter, CanvasItem.TEXTURE_FILTER_LINEAR,
		"SkinDef defaults to LINEAR so existing skins stay unchanged")
	var neon: SkinDef = load("res://data/art/neon_synthwave.tres")
	assert_not_null(neon)
	assert_eq(neon.texture_filter, CanvasItem.TEXTURE_FILTER_LINEAR,
		"Level 1 neon_synthwave art remains LINEAR")


func test_skinned_sprite_uses_skin_filter() -> void:
	var nearest := _skin("test_nearest", CanvasItem.TEXTURE_FILTER_NEAREST)
	var linear := _skin("test_linear", CanvasItem.TEXTURE_FILTER_LINEAR)
	SkinLibrary.set_level_art(nearest, null)
	var sprite: SkinnedSprite = add_child_autofree(SkinnedSprite.new())
	sprite.asset_key = "enemy_dart"
	sprite.refresh()
	assert_true(sprite.has_texture())
	assert_eq(sprite.texture_filter, CanvasItem.TEXTURE_FILTER_NEAREST,
		"SkinnedSprite applies NEAREST from the active skin")
	SkinLibrary.set_level_art(linear, null)
	EventBus.skin_changed.emit(SkinLibrary.LEVEL_STYLE, linear.display_name)
	assert_eq(sprite.texture_filter, CanvasItem.TEXTURE_FILTER_LINEAR,
		"SkinnedSprite updates to LINEAR when skin changes")
	SkinLibrary.set_level_art(null, null)
	EventBus.skin_changed.emit(SkinLibrary.LEVEL_STYLE, "placeholder")
	assert_false(sprite.has_texture())
	assert_eq(sprite.texture_filter, CanvasItem.TEXTURE_FILTER_LINEAR,
		"SkinnedSprite falls back to LINEAR when using placeholder art")


func test_parallax_backdrop_uses_level_art_filter() -> void:
	var backdrop: ParallaxBackdrop = add_child_autofree(ParallaxBackdrop.new())
	backdrop.setup(STAGE)
	assert_gt(backdrop.layers.size(), 0)
	for px in backdrop.layers:
		var sprite := px.get_child(0) as Sprite2D
		assert_eq(sprite.texture_filter, CanvasItem.TEXTURE_FILTER_LINEAR,
			"ParallaxBackdrop falls back to LINEAR with no active level")
	LevelLibrary.activate(_level(CanvasItem.TEXTURE_FILTER_NEAREST))
	assert_eq(backdrop.visible_layer_count(), 1)
	var bg_sprite := backdrop.layers[0].get_child(0) as Sprite2D
	assert_eq(bg_sprite.texture_filter, CanvasItem.TEXTURE_FILTER_NEAREST,
		"ParallaxBackdrop uses NEAREST from the active level's art set")
	LevelLibrary.activate(_level(CanvasItem.TEXTURE_FILTER_LINEAR))
	assert_eq(bg_sprite.texture_filter, CanvasItem.TEXTURE_FILTER_LINEAR,
		"ParallaxBackdrop updates to LINEAR when the active level changes")


func test_level_2_art_is_nearest() -> void:
	var level_2 := LevelLibrary.by_id(&"level_2")
	assert_not_null(level_2, "level_2 exists")
	assert_not_null(level_2.art, "level_2 has an art set")
	assert_eq(level_2.art.texture_filter, CanvasItem.TEXTURE_FILTER_NEAREST,
		"Level 2 hard-surface pixel art uses NEAREST filtering")
	assert_not_null(level_2.protagonist, "level_2 keeps the neon protagonist")
	assert_eq(level_2.protagonist.texture_filter, CanvasItem.TEXTURE_FILTER_LINEAR,
		"Neon protagonist stays LINEAR")
	var level_1 := LevelLibrary.by_id(&"level_1")
	assert_not_null(level_1)
	assert_eq(level_1.art.texture_filter, CanvasItem.TEXTURE_FILTER_LINEAR,
		"Level 1 stays LINEAR")
