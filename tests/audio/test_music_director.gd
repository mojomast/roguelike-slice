extends GutTest
## AUD-2: data-driven music. Cues are MusicDefs in data/music/, the
## SoundtrackDef maps game moments to cues, levels pick their stage loop,
## and the MusicDirector follows the EventBus.

const STYLES := ["neon_synthwave", "hardsurface_pixel", "lowpoly_flat", "toon_cel", "biomech"]

var _md: MusicDirector


func _cues() -> Array[MusicDef]:
	var out: Array[MusicDef] = []
	for res in ResourceDirectory.load_all("res://data/music"):
		if res is MusicDef:
			out.append(res)
	return out


func _director() -> MusicDirector:
	_md = MusicDirector.new()
	add_child_autofree(_md)
	return _md


func after_each() -> void:
	LevelLibrary.reset()
	AudioServer.set_bus_volume_db(MusicDirector.ensure_bus(), 0.0)


func test_every_music_def_validates() -> void:
	var cues := _cues()
	assert_gte(cues.size(), 14, "title, 5 stages, boss, draft, game over x2, clear, victory, warning, power-up")
	for cue in cues:
		assert_eq(cue.validate(), PackedStringArray(), String(cue.id))


func test_loop_is_seamless_length() -> void:
	for cue in _cues():
		if cue.is_loop():
			assert_almost_eq(cue.stream.get_length(), cue.musical_length(), 0.02, "%s is cut to whole bars" % cue.id)
			assert_gte(cue.musical_length(), 45.0, "%s loop is long enough not to grate" % cue.id)


func test_stings_are_short() -> void:
	for cue in _cues():
		if not cue.is_loop():
			assert_lt(cue.stream.get_length(), 20.0, String(cue.id))


func test_soundtrack_covers_every_moment() -> void:
	var st: SoundtrackDef = load(MusicDirector.DEFAULT_SOUNDTRACK)
	for field in ["title", "stage", "boss", "boss_warning", "draft", "stage_clear", "victory", "game_over_sting", "game_over"]:
		assert_not_null(st.get(field), field)
	for style in STYLES:
		var cue := st.for_style(style)
		assert_not_null(cue, style)
		assert_eq(cue.art_style, style, "%s has its own stage loop" % style)
		assert_true(cue.is_loop())
	assert_eq(st.for_style("no_such_style"), st.stage)
	assert_true(st.boss_warning.hold_queue and st.stage_clear.hold_queue)


func test_level_one_plays_neon_synthwave() -> void:
	var level := LevelLibrary.all()[0]
	assert_not_null(level.music)
	assert_eq(level.music.id, &"stage_neon_synthwave")
	assert_eq(level.music.art_style, level.art.id)


func test_music_bus_exists() -> void:
	_director()
	assert_gte(AudioServer.get_bus_index(MusicDirector.BUS), 0)


func test_title_state_plays_title() -> void:
	var md := _director()
	EventBus.state_changed.emit("title")
	assert_eq(md.current, md.soundtrack.title)


func test_sector_start_plays_level_music() -> void:
	var md := _director()
	LevelLibrary.activate(LevelLibrary.all()[0])
	EventBus.sector_started.emit(0, 3, "Neon Reef")
	assert_eq(md.current.id, &"stage_neon_synthwave")
	LevelLibrary.activate(null)
	assert_eq(md.stage_music(), md.soundtrack.stage, "no level falls back to the soundtrack")


func test_boss_warning_queues_boss_music() -> void:
	var md := _director()
	EventBus.sector_started.emit(0, 3, "x")
	EventBus.boss_warning.emit("Core Warden")
	assert_eq(md.sting, md.soundtrack.boss_warning)
	assert_null(md.current)
	EventBus.boss_spawned.emit("Core Warden")
	assert_eq(md.sting, md.soundtrack.boss_warning, "the warning finishes before the boss loop")
	assert_eq(md.queued, md.soundtrack.boss)
	md._on_sting_finished()
	assert_eq(md.current, md.soundtrack.boss)
	assert_null(md.sting)


func test_stage_clear_holds_the_draft_loop() -> void:
	var md := _director()
	EventBus.sector_cleared.emit(0)
	assert_eq(md.sting, md.soundtrack.stage_clear)
	EventBus.state_changed.emit("draft")
	assert_eq(md.queued, md.soundtrack.draft)
	md._on_sting_finished()
	assert_eq(md.current, md.soundtrack.draft)


func test_loss_plays_game_over_sting_then_loop() -> void:
	var md := _director()
	EventBus.run_ended.emit(false, {})
	assert_eq(md.sting, md.soundtrack.game_over_sting)
	md._on_sting_finished()
	assert_eq(md.current, md.soundtrack.game_over)


func test_win_plays_victory_then_title() -> void:
	var md := _director()
	EventBus.sector_cleared.emit(2)
	EventBus.run_ended.emit(true, {})
	assert_eq(md.sting, md.soundtrack.victory, "victory replaces the stage-clear sting on the last sector")
	md._on_sting_finished()
	assert_eq(md.current, md.soundtrack.title)


func test_new_run_cuts_the_game_over_sting() -> void:
	var md := _director()
	EventBus.run_ended.emit(false, {})
	EventBus.sector_started.emit(0, 3, "x")
	assert_null(md.sting)
	assert_eq(md.current, md.stage_music())


func test_death_ducks_music() -> void:
	var md := _director()
	var bus := MusicDirector.ensure_bus()
	EventBus.player_died.emit(Vector2.ZERO, 2)
	assert_almost_eq(AudioServer.get_bus_volume_db(bus), MusicDirector.DUCK_DB, 0.01)
	md._process(MusicDirector.DUCK_TIME + 0.1)
	assert_almost_eq(AudioServer.get_bus_volume_db(bus), 0.0, 0.01)
