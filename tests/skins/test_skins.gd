extends GutTest
## Skin resolution follows docs/ASSET_CONTRACT.md; placeholders fill gaps.

const DIR := "user://test_skin_style"


func before_all() -> void:
	DirAccess.make_dir_recursive_absolute(DIR)
	var ship := Image.create(256, 128, false, Image.FORMAT_RGBA8)
	ship.fill(Color(0.2, 0.8, 1.0, 1.0))
	ship.save_png(DIR + "/player_ship.png")
	ship.save_png(DIR + "/player_ship_n.png")
	var strip := Image.create(128 * 4, 96, false, Image.FORMAT_RGBA8)
	strip.fill(Color(1, 0.3, 0.4, 1))
	strip.save_png(DIR + "/enemy_dart_strip4.png")


func after_all() -> void:
	for f in DirAccess.get_files_at(DIR):
		DirAccess.remove_absolute(DIR + "/" + f)
	DirAccess.remove_absolute(DIR)
	SkinLibrary.rescan()


func _skin() -> SkinDef:
	var s := SkinDef.new()
	s.id = "test_style"
	s.display_name = "Test Style"
	s.root_dir = DIR
	return s


func test_static_sprite_with_normal_map() -> void:
	var e := _skin().lookup("player_ship")
	assert_false(e.is_empty())
	assert_eq(int(e.frames), 1)
	assert_true(e.texture is CanvasTexture, "normal map wraps the sprite in a CanvasTexture")


func test_strip_frames() -> void:
	var e := _skin().lookup("enemy_dart")
	assert_eq(int(e.frames), 4)
	assert_eq(e.frame_size, Vector2(128, 96))


func test_missing_asset_falls_back_to_placeholder() -> void:
	assert_true(_skin().lookup("boss_core_warden").is_empty())
	assert_true(SkinDef.new().lookup("player_ship").is_empty(), "placeholder skin has no files")


func test_switching_style_reskins_live_sprites() -> void:
	SkinLibrary.rescan()
	SkinLibrary.set_level_art(null, null)
	SkinLibrary.all().append(_skin())
	var sprite: SkinnedSprite = add_child_autofree(SkinnedSprite.new())
	sprite.asset_key = "player_ship"
	assert_false(sprite.has_texture())
	assert_true(SkinLibrary.select("test_style"))
	EventBus.skin_changed.emit("test_style", "Test Style")
	assert_true(sprite.has_texture())
	SkinLibrary.select(SkinLibrary.LEVEL_STYLE)


func test_hit_flash_uses_instance_uniform() -> void:
	var sprite: SkinnedSprite = add_child_autofree(SkinnedSprite.new())
	sprite.flash(0.1)
	assert_almost_eq(sprite.flash_amount(), 1.0, 0.001)
	assert_eq(sprite.material, SkinnedSprite.FLASH_MATERIAL)
