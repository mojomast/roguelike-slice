extends GutTest
## Art sets find PNGs anywhere under their folders (first folder wins),
## translate art workers' file names through the key map, and the
## protagonist set wins for the hero's keys in every level.

const ROOT := "user://test_level_art"
const LEVEL_DIR := ROOT + "/level1"
const AUDITION_DIR := ROOT + "/audition"
const OTHER_DIR := ROOT + "/other_style"
const KEYS := preload("res://data/art/audition_keys.tres")
## Required names in the art workers' shared asset list (the thruster strip is
## optional and not used).
const AUDITION_NAMES := ["player_ship", "enemy_drone", "enemy_gunship", "boss_core",
	"bullet_player", "bullet_enemy", "bg_layer_far", "bg_layer_mid", "bg_layer_near"]
## Names that already are game keys (or LevelDef background keys).
const GAME_KEYS := ["player_ship", "bullet_player", "bg_layer_far", "bg_layer_mid", "bg_layer_near"]


func _png(path: String, w: int, h: int) -> void:
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(1, 0.3, 0.8, 1))
	img.save_png(path)


func before_all() -> void:
	_png(LEVEL_DIR + "/sprites/enemies/enemy_drone.png", 96, 96)
	_png(LEVEL_DIR + "/.hidden/boss_core.png", 10, 10)
	_png(AUDITION_DIR + "/enemy_drone.png", 64, 64)
	_png(AUDITION_DIR + "/boss_core.png", 384, 256)
	_png(AUDITION_DIR + "/player_ship.png", 128, 64)
	_png(AUDITION_DIR + "/player_ship_thruster.png", 512, 64)
	_png(OTHER_DIR + "/player_ship.png", 200, 100)
	_png(OTHER_DIR + "/enemy_dart.png", 50, 30)


func after_all() -> void:
	_remove(ROOT)
	LevelLibrary.reset()
	SkinLibrary.select(SkinLibrary.LEVEL_STYLE)


func before_each() -> void:
	SkinLibrary.select(SkinLibrary.LEVEL_STYLE)


func _remove(dir: String) -> void:
	for d in DirAccess.get_directories_at(dir):
		_remove(dir.path_join(d))
	for f in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir.path_join(f))
	DirAccess.remove_absolute(dir)


func _art(dirs: Array, only: PackedStringArray = PackedStringArray()) -> SkinDef:
	var s := SkinDef.new()
	s.id = "test_art_%d" % dirs.size()
	s.search_dirs = PackedStringArray(dirs)
	s.key_map = KEYS
	s.only_keys = only
	s.fit_to_size = true
	return s


func test_search_is_recursive_and_first_folder_wins() -> void:
	var e := _art([LEVEL_DIR, AUDITION_DIR]).lookup("enemy_dart")
	assert_false(e.is_empty())
	assert_string_contains(String(e.path), "/level1/sprites/enemies/", "nested level art beats the audition")
	assert_eq(e.frame_size, Vector2(96, 96))


func test_falls_back_to_later_folders_and_skips_hidden() -> void:
	var e := _art([LEVEL_DIR, AUDITION_DIR]).lookup("boss_core_warden")
	assert_string_contains(String(e.path), "/audition/", "dot-folders are never scanned")
	assert_eq(e.frame_size, Vector2(384, 256))


func test_alias_list_naming_the_key_prefers_the_animated_strip() -> void:
	var art := _art([AUDITION_DIR])
	assert_eq(int(art.lookup("player_ship").frames), 1, "the key itself wins by default")
	var km := ArtKeyMap.new()
	km.aliases = {"player_ship": PackedStringArray(["player_ship_thruster", "player_ship"])}
	km.frame_counts = {"player_ship_thruster": 4}
	art = _art([AUDITION_DIR])
	art.key_map = km
	var e := art.lookup("player_ship")
	assert_eq(int(e.frames), 4)
	assert_eq(e.frame_size, Vector2(128, 64))


func test_missing_folders_mean_placeholders() -> void:
	assert_true(_art(["user://nowhere"]).lookup("enemy_dart").is_empty())
	assert_eq(_art(["user://nowhere"]).file_count(), 0)


func test_shipped_key_map_covers_every_audition_name() -> void:
	var reachable := {}
	for key: String in KEYS.aliases:
		for stem in KEYS.candidates(key):
			reachable[stem] = true
	for name: String in AUDITION_NAMES:
		assert_true(reachable.has(name) or GAME_KEYS.has(name), "%s maps to a game key" % name)


func test_protagonist_wins_in_every_level() -> void:
	var hero := _art([AUDITION_DIR], PackedStringArray(["player_ship"]))
	SkinLibrary.set_level_art(_art([OTHER_DIR]), hero)
	assert_string_contains(String(SkinLibrary.lookup("player_ship").path), "/audition/")
	assert_string_contains(String(SkinLibrary.lookup("enemy_dart").path), "/other_style/",
		"non-hero keys come from the level's art")
	SkinLibrary.set_level_art(_art([LEVEL_DIR]), hero)
	assert_string_contains(String(SkinLibrary.lookup("player_ship").path), "/audition/")


func test_style_override_replaces_level_art_but_keeps_the_hero() -> void:
	var hero := _art([AUDITION_DIR], PackedStringArray(["player_ship"]))
	SkinLibrary.set_level_art(_art([LEVEL_DIR]), hero)
	var other := _art([OTHER_DIR])
	other.id = "test_override_style"
	SkinLibrary.all().append(other)
	assert_true(SkinLibrary.select("test_override_style"))
	assert_eq(SkinLibrary.active_art(), other)
	assert_string_contains(String(SkinLibrary.lookup("enemy_dart").path), "/other_style/")
	assert_string_contains(String(SkinLibrary.lookup("player_ship").path), "/audition/")
	SkinLibrary.rescan()


func test_fit_to_size_matches_logical_size() -> void:
	var entry := {"frame_size": Vector2(128, 64), "fit": true, "fit_scale": 1.0}
	assert_eq(SkinnedSprite.draw_size_for(entry, Vector2(64, 32)), Vector2(64, 32))
	entry.frame_size = Vector2(64, 64)
	assert_eq(SkinnedSprite.draw_size_for(entry, Vector2(44, 28)), Vector2(28, 28), "keeps aspect")
	assert_eq(SkinnedSprite.draw_size_for({"frame_size": Vector2(128, 64), "pixel_scale": 0.5}, Vector2(10, 10)),
		Vector2(64, 32), "non-fit sets use pixel_scale")


func test_level_style_is_the_default_and_underscore_folders_are_not_styles() -> void:
	SkinLibrary.rescan()
	assert_eq(SkinLibrary.ids()[0], SkinLibrary.LEVEL_STYLE)
	assert_has(SkinLibrary.ids(), "placeholder")
	assert_does_not_have(SkinLibrary.ids(), "protagonist_neon", "hero-only sets are not styles")
	for id in SkinLibrary.ids():
		assert_false(id.begins_with("_"), id)
