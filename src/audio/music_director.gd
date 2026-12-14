class_name MusicDirector
extends Node
## Data-driven music. Plays MusicDefs from a SoundtrackDef in answer to
## EventBus events; stage and boss music come from the active LevelDef, so a
## new level (or art style) gets its own music with no code.
##
##   state "title"   -> soundtrack.title
##   sector_started  -> level.music (else soundtrack.stage); brings in bass layer
##   track segment   -> the segment's music cue, if it has one
##   boss_warning    -> layered: brings in drums; single-stream: warning sting then boss loop
##   boss_spawned    -> layered: brings in lead; single-stream: level.boss_music (else soundtrack.boss)
##   sector_cleared  -> stage_clear sting (holds the next loop until it ends)
##   state "draft"   -> soundtrack.draft
##   run_ended       -> victory sting then title, or game-over sting then the game-over loop
##   player_died     -> ducks the music bus for DUCK_TIME seconds
##
## Reacts to EventBus only and never calls gameplay. Plays on the "Music" bus
## (created at runtime if the bus layout has none).

const BUS := &"Music"
const DEFAULT_SOUNDTRACK := "res://data/music/soundtrack.tres"
const DUCK_DB := -12.0
const DUCK_TIME := 1.0
const SILENT_DB := -60.0
const STING_FADEOUT := 0.25
const DEFAULT_CROSSFADE := 0.75
const DEFAULT_LAYER_FADE := 0.6

const INTENSITY_PAD := MusicDef.LAYER_PAD
const INTENSITY_BASS := MusicDef.LAYER_BASS
const INTENSITY_DRUMS := MusicDef.LAYER_DRUMS
const INTENSITY_LEAD := MusicDef.LAYER_LEAD

@export var soundtrack: SoundtrackDef
## Seconds to crossfade between two loops.
@export var crossfade: float = DEFAULT_CROSSFADE
## Seconds to fade an intensity layer in or out.
@export var layer_fade: float = DEFAULT_LAYER_FADE

## Loop playing now, or null while a sting plays.
var current: MusicDef
## Sting playing now.
var sting: MusicDef
## Loop that starts when the sting ends.
var queued: MusicDef
var duck_left := 0.0
## Active intensity layer (0 = pad, 1 = +bass, 2 = +drums, 3 = +lead).
var intensity: int = INTENSITY_PAD

var _loops: Array[AudioStreamPlayer] = []
var _layer_deck_a: Array[AudioStreamPlayer] = []
var _layer_deck_b: Array[AudioStreamPlayer] = []
var _active := 0
var _sting_player: AudioStreamPlayer
var _tweens: Dictionary = {}
var _pre_duck_db := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	ensure_bus()
	if soundtrack == null and ResourceLoader.exists(DEFAULT_SOUNDTRACK):
		soundtrack = load(DEFAULT_SOUNDTRACK)
	for i in 2:
		var p := AudioStreamPlayer.new()
		p.bus = BUS
		p.volume_db = SILENT_DB
		add_child(p)
		_loops.append(p)
	_sting_player = AudioStreamPlayer.new()
	_sting_player.bus = BUS
	add_child(_sting_player)
	_sting_player.finished.connect(_on_sting_finished)
	EventBus.state_changed.connect(_on_state_changed)
	EventBus.sector_started.connect(_on_sector_started)
	EventBus.track_segment_entered.connect(_on_track_segment)
	EventBus.boss_warning.connect(_on_boss_warning)
	EventBus.boss_spawned.connect(_on_boss_spawned)
	EventBus.sector_cleared.connect(_on_sector_cleared)
	EventBus.run_ended.connect(_on_run_ended)
	EventBus.player_died.connect(_on_player_died)


func _exit_tree() -> void:
	# Nothing may outlive the director: an active Ogg playback chain (player ->
	# stream -> OggPacketSequence) leaked on a cold boot+quit because the scene
	# left the tree while the loop was still playing. Kill fades, stop every
	# player we own and drop its stream reference so the audio server releases it.
	for p in _owned_players():
		_kill_tween(p)
		p.stop()
		p.stream = null
	_tweens.clear()


func _process(delta: float) -> void:
	if duck_left > 0.0:
		duck_left -= delta
		if duck_left <= 0.0:
			duck_left = 0.0
			AudioServer.set_bus_volume_db(ensure_bus(), _pre_duck_db)


## Every AudioStreamPlayer this director has created (loops, both layer decks,
## and the sting player). Used by teardown so no playback survives the scene.
func _owned_players() -> Array[AudioStreamPlayer]:
	var out: Array[AudioStreamPlayer] = []
	out.append_array(_loops)
	out.append_array(_layer_deck_a)
	out.append_array(_layer_deck_b)
	if _sting_player != null:
		out.append(_sting_player)
	return out


static func ensure_bus() -> int:
	var idx := AudioServer.get_bus_index(BUS)
	if idx < 0:
		AudioServer.add_bus()
		idx = AudioServer.bus_count - 1
		AudioServer.set_bus_name(idx, BUS)
		AudioServer.set_bus_send(idx, &"Master")
	return idx


## Stage loop for the active level (LevelDef.music, else the soundtrack's).
func stage_music() -> MusicDef:
	var level := LevelLibrary.current()
	if level != null and level.music != null:
		return level.music
	return soundtrack.stage if soundtrack else null


## Boss loop for the active level (LevelDef.boss_music, else the soundtrack's).
func boss_music() -> MusicDef:
	var level := LevelLibrary.current()
	if level != null and level.boss_music != null:
		return level.boss_music
	return soundtrack.boss if soundtrack else null


## Crossfades to a loop. While a holding sting plays, the loop waits for it.
func play_loop(def: MusicDef) -> void:
	if def == null:
		return
	if sting != null and sting.hold_queue:
		queued = def
		return
	if sting != null:
		_stop_sting()
	queued = null
	if def == current and _is_slot_playing(_active):
		if def.is_layered():
			_apply_layers(layer_fade)
		return
	current = def
	var old_slot := _active
	_active = 1 - _active
	_fade_out_slot(old_slot, crossfade)
	if def.is_layered():
		_start_layered(def, _active)
	else:
		_stop_deck(_active)
		var p := _loops[_active]
		p.stream = _prepare_stream(def.stream, def)
		p.volume_db = SILENT_DB
		p.play()
		_fade(p, def.volume_db, crossfade)


## Plays a one-shot cue over silence, then starts `then` (if any).
func play_sting(def: MusicDef, then: MusicDef = null) -> void:
	if def == null:
		play_loop(then)
		return
	sting = def
	queued = then
	current = null
	for slot in 2:
		_fade_out_slot(slot, STING_FADEOUT)
	_sting_player.stream = _prepare_stream(def.stream, def)
	_sting_player.volume_db = def.volume_db
	_sting_player.play()


## Sets the active intensity layer (0 = pad, 1 = +bass, 2 = +drums, 3 = +lead)
## and fades stems on the current layered cue (if any).
func set_intensity(level: int, fade: float = -1.0) -> void:
	intensity = clampi(level, INTENSITY_PAD, INTENSITY_LEAD)
	var seconds := layer_fade if fade < 0.0 else fade
	if current != null and current.is_layered():
		_apply_layers(seconds)


func is_layer_active(index: int) -> bool:
	return current != null and current.is_layered() and index >= 0 and index < current.layers.size() and index <= intensity


## Target volume in dB for layer `index` of the current layered cue.
func layer_target_db(index: int) -> float:
	if current == null or not current.is_layered():
		return SILENT_DB
	if index < 0 or index >= current.layers.size():
		return SILENT_DB
	if index <= intensity:
		return current.volume_db + current.layer_gain_db(index)
	return SILENT_DB


## Active synced stem players for the current layered cue (empty for single-stream cues).
func active_layer_players() -> Array[AudioStreamPlayer]:
	var out: Array[AudioStreamPlayer] = []
	if current == null or not current.is_layered():
		return out
	var deck := _deck(_active)
	var count := mini(current.layers.size(), deck.size())
	for i in count:
		out.append(deck[i])
	return out


func duck() -> void:
	var idx := ensure_bus()
	if duck_left <= 0.0:
		_pre_duck_db = AudioServer.get_bus_volume_db(idx)
	duck_left = DUCK_TIME
	AudioServer.set_bus_volume_db(idx, _pre_duck_db + DUCK_DB)


func _deck(slot: int) -> Array[AudioStreamPlayer]:
	return _layer_deck_a if slot == 0 else _layer_deck_b


func _ensure_layer_deck(slot: int, count: int) -> Array[AudioStreamPlayer]:
	var deck := _deck(slot)
	while deck.size() < count:
		var p := AudioStreamPlayer.new()
		p.bus = BUS
		p.volume_db = SILENT_DB
		add_child(p)
		deck.append(p)
	return deck


func _start_layered(def: MusicDef, slot: int) -> void:
	_stop_player(_loops[slot])
	var count := def.layers.size()
	var deck := _ensure_layer_deck(slot, count)
	for i in range(count, deck.size()):
		_stop_player(deck[i])
	for i in count:
		var p := deck[i]
		_kill_tween(p)
		p.stream = _prepare_stream(def.layers[i], def)
		p.volume_db = SILENT_DB
	# Start all stems together so muted layers stay phase-locked when faded in.
	for i in count:
		deck[i].play(0.0)
	for i in count:
		var target := layer_target_db(i)
		if target > SILENT_DB:
			_fade(deck[i], target, crossfade)


func _apply_layers(fade: float) -> void:
	if current == null or not current.is_layered():
		return
	var deck := _deck(_active)
	var count := mini(current.layers.size(), deck.size())
	for i in count:
		_fade(deck[i], layer_target_db(i), fade)


func _is_slot_playing(slot: int) -> bool:
	if _loops[slot].playing:
		return true
	for p in _deck(slot):
		if p.playing:
			return true
	return false


func _fade_out_slot(slot: int, seconds: float) -> void:
	if _loops[slot].playing:
		_fade(_loops[slot], SILENT_DB, seconds, true)
	for p in _deck(slot):
		if p.playing:
			_fade(p, SILENT_DB, seconds, true)


func _stop_deck(slot: int) -> void:
	for p in _deck(slot):
		_stop_player(p)


func _stop_player(p: AudioStreamPlayer) -> void:
	_kill_tween(p)
	p.stop()
	p.volume_db = SILENT_DB


func _kill_tween(p: AudioStreamPlayer) -> void:
	var old: Tween = _tweens.get(p)
	if old != null and old.is_valid():
		old.kill()
	_tweens.erase(p)


func _prepare_stream(s: AudioStream, def: MusicDef) -> AudioStream:
	if s is AudioStreamOggVorbis:
		(s as AudioStreamOggVorbis).loop = def.is_loop()
		(s as AudioStreamOggVorbis).loop_offset = def.loop_offset
	elif s is AudioStreamWAV:
		var wav := s as AudioStreamWAV
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD if def.is_loop() else AudioStreamWAV.LOOP_DISABLED
		if def.is_loop() and wav.loop_end <= 0:
			var bytes_per_frame := (2 if wav.format == AudioStreamWAV.FORMAT_16_BITS else 1) * (2 if wav.stereo else 1)
			if bytes_per_frame > 0:
				wav.loop_begin = int(def.loop_offset * wav.mix_rate)
				wav.loop_end = wav.data.size() / bytes_per_frame
	return s


func _fade(p: AudioStreamPlayer, db: float, seconds: float, stop_after: bool = false) -> void:
	_kill_tween(p)
	if seconds <= 0.0 or not is_inside_tree():
		p.volume_db = db
		if stop_after:
			p.stop()
		return
	var t := create_tween()
	t.tween_property(p, "volume_db", db, seconds)
	if stop_after:
		t.tween_callback(p.stop)
	_tweens[p] = t


func _stop_sting() -> void:
	sting = null
	_sting_player.stop()


func _on_sting_finished() -> void:
	sting = null
	var next := queued
	queued = null
	if next != null:
		play_loop(next)


## A level track segment's music cue (SegmentDef.music), if any.
func segment_music(index: int) -> MusicDef:
	var level := LevelLibrary.current()
	if level == null or level.track == null or index < 0 or index >= level.track.size():
		return null
	return level.track.segments[index].music


func _on_track_segment(index: int, _id: StringName, _name: String) -> void:
	var cue := segment_music(index)
	if cue != null and cue != current:
		play_loop(cue)


func _cue(field: StringName) -> MusicDef:
	return soundtrack.get(field) as MusicDef if soundtrack else null


func _on_state_changed(state_name: String) -> void:
	match state_name:
		"title":
			intensity = INTENSITY_PAD
			play_loop(_cue(&"title"))
		"draft":
			intensity = INTENSITY_PAD
			play_loop(_cue(&"draft"))


func _on_sector_started(_index: int, _total: int, _stage_name: String) -> void:
	intensity = INTENSITY_BASS
	play_loop(stage_music())


func _on_boss_warning(_boss_name: String) -> void:
	set_intensity(INTENSITY_DRUMS)
	if current == null or not current.is_layered():
		play_sting(_cue(&"boss_warning"), boss_music())


func _on_boss_spawned(_boss_name: String) -> void:
	set_intensity(INTENSITY_LEAD)
	if current == null or not current.is_layered():
		play_loop(boss_music())


func _on_sector_cleared(_index: int) -> void:
	intensity = INTENSITY_PAD
	play_sting(_cue(&"stage_clear"), _cue(&"draft"))


func _on_run_ended(won: bool, _stats: Dictionary) -> void:
	intensity = INTENSITY_PAD
	if won:
		play_sting(_cue(&"victory"), _cue(&"title"))
	else:
		play_sting(_cue(&"game_over_sting"), _cue(&"game_over"))


func _on_player_died(_position: Vector2, _lives_left: int) -> void:
	duck()
