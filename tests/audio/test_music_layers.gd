extends GutTest
## AUD-1: music intensity layers on top of AUD-2's MusicDirector.
## Layered MusicDefs play synced stem players (pad, bass, drums, lead) on the
## Music bus and fade layers from EventBus signals, while single-stream cues
## remain unchanged.

const MIX_RATE := 8000
const LAYER_GAINS := [0.0, -1.5, -2.0, -1.0]

var _md: MusicDirector


func _make_wav(freq: float, seconds: float = 0.5) -> AudioStreamWAV:
	var frames := int(seconds * MIX_RATE)
	var data := PackedByteArray()
	data.resize(frames * 2)
	for i in frames:
		var sample := sin(TAU * freq * float(i) / float(MIX_RATE)) * 0.25
		data.encode_s16(i * 2, int(clampf(sample, -1.0, 1.0) * 32767.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = MIX_RATE
	wav.stereo = false
	wav.data = data
	return wav


func _make_layered_cue(id: StringName = &"test_layered_stage") -> MusicDef:
	var def := MusicDef.new()
	def.id = id
	def.display_name = "Test Layered Stage"
	def.kind = &"loop"
	def.bpm = 120.0
	def.bars = 1
	def.volume_db = -1.0
	def.layers = [
		_make_wav(220.0),
		_make_wav(110.0),
		_make_wav(165.0),
		_make_wav(440.0),
	]
	def.layer_gains_db = PackedFloat32Array(LAYER_GAINS)
	return def


func _director(instant_fades: bool = true) -> MusicDirector:
	_md = MusicDirector.new()
	if instant_fades:
		_md.crossfade = 0.0
		_md.layer_fade = 0.0
	add_child_autofree(_md)
	return _md


func after_each() -> void:
	LevelLibrary.reset()
	AudioServer.set_bus_volume_db(MusicDirector.ensure_bus(), 0.0)


func test_layers_follow_boss_warning() -> void:
	var cue := _make_layered_cue()
	assert_eq(cue.validate(), PackedStringArray(), "layered MusicDef validates with no single stream")
	assert_true(cue.is_layered())

	var md := _director(true)
	var st: SoundtrackDef = md.soundtrack.duplicate()
	st.stage = cue
	md.soundtrack = st

	# Base intensity: pad only, all 4 stem players synced on the Music bus.
	md.play_loop(cue)
	var players := md.active_layer_players()
	assert_eq(players.size(), MusicDef.LAYER_COUNT)
	for p in players:
		assert_eq(p.bus, MusicDirector.BUS)
		assert_true(p.playing, "all stem players run in sync even while muted")
	assert_almost_eq(players[MusicDef.LAYER_PAD].volume_db, cue.volume_db + LAYER_GAINS[0], 0.01)
	assert_almost_eq(players[MusicDef.LAYER_BASS].volume_db, MusicDirector.SILENT_DB, 0.01)
	assert_almost_eq(players[MusicDef.LAYER_DRUMS].volume_db, MusicDirector.SILENT_DB, 0.01)
	assert_almost_eq(players[MusicDef.LAYER_LEAD].volume_db, MusicDirector.SILENT_DB, 0.01)

	# Sector start brings in bass.
	EventBus.sector_started.emit(0, 3, "Layered Sector")
	assert_eq(md.current, cue)
	assert_eq(md.intensity, MusicDirector.INTENSITY_BASS)
	assert_almost_eq(players[MusicDef.LAYER_PAD].volume_db, cue.volume_db + LAYER_GAINS[0], 0.01)
	assert_almost_eq(players[MusicDef.LAYER_BASS].volume_db, cue.volume_db + LAYER_GAINS[1], 0.01)
	assert_almost_eq(players[MusicDef.LAYER_DRUMS].volume_db, MusicDirector.SILENT_DB, 0.01)
	assert_almost_eq(players[MusicDef.LAYER_LEAD].volume_db, MusicDirector.SILENT_DB, 0.01)

	# Boss warning brings in drums while keeping the layered cue playing.
	EventBus.boss_warning.emit("Core Warden")
	assert_eq(md.current, cue, "layered cue stays active on boss warning")
	assert_null(md.sting)
	assert_eq(md.intensity, MusicDirector.INTENSITY_DRUMS)
	assert_true(md.is_layer_active(MusicDef.LAYER_DRUMS))
	assert_false(md.is_layer_active(MusicDef.LAYER_LEAD))
	assert_almost_eq(players[MusicDef.LAYER_DRUMS].volume_db, cue.volume_db + LAYER_GAINS[2], 0.01)
	assert_almost_eq(players[MusicDef.LAYER_LEAD].volume_db, MusicDirector.SILENT_DB, 0.01)

	# Boss spawn brings in lead.
	EventBus.boss_spawned.emit("Core Warden")
	assert_eq(md.current, cue)
	assert_eq(md.intensity, MusicDirector.INTENSITY_LEAD)
	for i in MusicDef.LAYER_COUNT:
		assert_true(md.is_layer_active(i))
		assert_almost_eq(players[i].volume_db, cue.volume_db + LAYER_GAINS[i], 0.01)


func test_death_ducks_music() -> void:
	var cue := _make_layered_cue(&"test_layered_duck")
	var md := _director(true)
	var st: SoundtrackDef = md.soundtrack.duplicate()
	st.stage = cue
	md.soundtrack = st

	var bus := MusicDirector.ensure_bus()
	var base_db := -3.0
	AudioServer.set_bus_volume_db(bus, base_db)
	EventBus.sector_started.emit(0, 3, "Layered Sector")
	for p in md.active_layer_players():
		assert_eq(p.bus, MusicDirector.BUS)

	EventBus.player_died.emit(Vector2.ZERO, 2)
	assert_almost_eq(md.duck_left, MusicDirector.DUCK_TIME, 0.001)
	assert_almost_eq(AudioServer.get_bus_volume_db(bus), base_db + MusicDirector.DUCK_DB, 0.01)

	# Halfway through the 1 s duck, bus is still ducked; a second death refreshes without compounding.
	md._process(MusicDirector.DUCK_TIME * 0.5)
	assert_gt(md.duck_left, 0.0)
	EventBus.player_died.emit(Vector2.ZERO, 1)
	assert_almost_eq(AudioServer.get_bus_volume_db(bus), base_db + MusicDirector.DUCK_DB, 0.01)

	# After DUCK_TIME elapses, bus returns to its pre-duck volume.
	md._process(MusicDirector.DUCK_TIME + 0.05)
	assert_almost_eq(md.duck_left, 0.0, 0.001)
	assert_almost_eq(AudioServer.get_bus_volume_db(bus), base_db, 0.01)


func test_single_stream_cues_unchanged() -> void:
	for res in ResourceDirectory.load_all("res://data/music"):
		if res is MusicDef:
			var shipped := res as MusicDef
			assert_false(shipped.is_layered(), "%s stays single-stream" % shipped.id)
			assert_eq(shipped.validate(), PackedStringArray(), String(shipped.id))

	var md := _director(true)
	EventBus.sector_started.emit(0, 3, "Single Stream Sector")
	assert_eq(md.current, md.soundtrack.stage)
	assert_eq(md.active_layer_players().size(), 0, "single-stream cue uses no layer players")

	# Boss warning still plays warning sting then boss loop for single-stream cues.
	EventBus.boss_warning.emit("Core Warden")
	assert_eq(md.sting, md.soundtrack.boss_warning)
	assert_null(md.current)
	assert_eq(md.queued, md.soundtrack.boss)
	md._on_sting_finished()
	assert_eq(md.current, md.soundtrack.boss)
	assert_eq(md.active_layer_players().size(), 0)

	# Switching from a layered cue to a single-stream cue stops the layer players cleanly.
	var layered := _make_layered_cue(&"test_switch_out")
	md.play_loop(layered)
	var layered_players := md.active_layer_players()
	assert_eq(layered_players.size(), MusicDef.LAYER_COUNT)
	md.play_loop(md.soundtrack.title)
	assert_eq(md.current, md.soundtrack.title)
	assert_eq(md.active_layer_players().size(), 0)
	for p in layered_players:
		assert_false(p.playing, "previous layered deck stops when switching to single stream")
