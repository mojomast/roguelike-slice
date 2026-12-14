extends GutTest
## Web export shrink: desktop presets keep lossless textures and original music.
## The web preset stays single-threaded (no SharedArrayBuffer / COOP-COEP) and
## excludes editor review sheets. The size policy itself is pure and is what
## tools/release/web_shrink applies only when the export feature tag is "web".

const Policy := preload("res://tools/release/web_shrink/policy.gd")
const DESKTOP_EXCLUDE := "tests/*,docs/*,addons/gut/*,tools/release/web_shrink/*,site/*"
const WEB_EXCLUDE := "tests/*,docs/*,addons/gut/*,tools/release/web_shrink/*,*_contact.png,*contact_sheet*,site/*"


func test_backdrops_are_lossy_candidates_and_ui_sprites_are_not() -> void:
	assert_true(Policy.texture_is_candidate("res://assets/level1/track/s01/sky.png", 1920, 1080))
	assert_true(Policy.texture_is_candidate("res://assets/level1/track/s05/terrain.png", 3264, 1080))
	assert_false(Policy.texture_is_candidate("res://assets/level1/player/player_ship_hero.png", 512, 256))
	assert_false(Policy.texture_is_candidate("res://assets/level1/enemies/enemy_carrier.png", 48, 44))
	assert_false(Policy.texture_is_candidate("res://assets/level5/explosion_large_strip10.png", 1280, 128))
	assert_false(Policy.texture_is_candidate("res://assets/level1/ui_hud/hud_frame.png", 1920, 1080))
	assert_false(Policy.texture_is_candidate("res://assets/ui/title.png", 1280, 720))
	assert_false(Policy.texture_is_candidate("res://assets/level5/track/_build_b/contact_sheet.png", 1920, 1080))
	assert_false(Policy.texture_is_candidate("res://assets/level1/bosses/boss_contact.png", 1920, 1080))


func test_lossy_replaces_a_texture_only_when_it_shrinks() -> void:
	assert_true(Policy.lossy_is_smaller(100, 1000))
	assert_true(Policy.lossy_is_smaller(849, 1000))
	assert_false(Policy.lossy_is_smaller(850, 1000))
	assert_false(Policy.lossy_is_smaller(900, 1000))
	assert_false(Policy.lossy_is_smaller(0, 1000))
	assert_true(Policy.lossy_is_smaller(10, 0))


func test_only_long_music_tracks_are_reencoded() -> void:
	assert_eq(int(Policy.MUSIC_BITRATE_K), 96)
	assert_true(Policy.music_needs_reencode("res://assets/music/title.ogg", 1164338))
	assert_false(Policy.music_needs_reencode("res://assets/music/power_up.ogg", 30653))
	assert_false(Policy.music_needs_reencode("res://assets/music/stage_clear.ogg", 131262))
	assert_false(Policy.music_needs_reencode("res://assets/audio/explode_big.ogg", 999999))
	assert_false(Policy.music_needs_reencode("res://assets/music/title.png", 999999))


func test_review_sheets_match_the_names_art_workers_write() -> void:
	assert_true(Policy.is_review_art("res://assets/level2/contact_sheet.png"))
	assert_true(Policy.is_review_art("res://assets/level1/track/_build_sky/contact_sheet.png"))
	assert_true(Policy.is_review_art("res://assets/poses_contact.png"))
	assert_true(Policy.is_review_art("res://assets/level5/enemies_a_contact.png"))
	assert_false(Policy.is_review_art("res://assets/level1/track/s08_core_arena/near.png"))
	assert_false(Policy.is_review_art("res://assets/level1/player/player_ship_hero.png"))


func test_desktop_presets_stay_lossless_and_web_stays_single_threaded() -> void:
	var cfg := ConfigFile.new()
	assert_eq(cfg.load("res://export_presets.cfg"), OK)
	var names := {}
	for section in cfg.get_sections():
		if cfg.has_section_key(section, "name"):
			names[cfg.get_value(section, "name")] = section
	for desktop in ["Windows Desktop", "Linux"]:
		var opts := str(names[desktop]) + ".options"
		assert_eq(str(cfg.get_value(str(names[desktop]), "exclude_filter")), DESKTOP_EXCLUDE)
		assert_true(bool(cfg.get_value(opts, "binary_format/embed_pck")))
		assert_true(bool(cfg.get_value(opts, "texture_format/s3tc_bptc")))
		assert_false(bool(cfg.get_value(opts, "texture_format/etc2_astc")))
	var web_section := str(names["Web"])
	var web_opts := web_section + ".options"
	assert_eq(str(cfg.get_value(web_section, "exclude_filter")), WEB_EXCLUDE)
	for pages in ["Linux Pages", "Windows Pages"]:
		assert_eq(str(cfg.get_value(str(names[pages]), "exclude_filter")), WEB_EXCLUDE)
	assert_false(bool(cfg.get_value(web_opts, "variant/thread_support")))
	assert_false(bool(cfg.get_value(web_opts, "variant/extensions_support")))
	assert_true(bool(cfg.get_value(web_opts, "vram_texture_compression/for_desktop")))
	assert_false(bool(cfg.get_value(web_opts, "vram_texture_compression/for_mobile")))
