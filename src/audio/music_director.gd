class_name MusicDirector
extends Node
## Data-driven music. Plays MusicDefs from a SoundtrackDef in answer to
## EventBus events; stage and boss music come from the active LevelDef, so a
## new level (or art style) gets its own music with no code.
##
##   state "title"   -> soundtrack.title
##   sector_started  -> level.music (else soundtrack.stage)
##   track segment   -> the segment's music cue, if it has one
##   boss_warning    -> boss_warning sting, then the boss loop
##   boss_spawned    -> level.boss_music (else soundtrack.boss)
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

@export var soundtrack: SoundtrackDef
## Seconds to crossfade between two loops.
@export var crossfade: float = 0.75

## Loop playing now, or null while a sting plays.
var current: MusicDef
## Sting playing now.
var sting: MusicDef
## Loop that starts when the sting ends.
var queued: MusicDef
var duck_left := 0.0

var _loops: Array[AudioStreamPlayer] = []
var _active := 0
var _sting_player: AudioStreamPlayer
var _tweens: Dictionary = {}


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


func _process(delta: float) -> void:
	if duck_left > 0.0:
		duck_left -= delta
		if duck_left <= 0.0:
			duck_left = 0.0
			AudioServer.set_bus_volume_db(ensure_bus(), 0.0)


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
	if def == current and _loops[_active].playing:
		return
	current = def
	var old := _loops[_active]
	_active = 1 - _active
	var p := _loops[_active]
	p.stream = _prepare(def)
	p.volume_db = SILENT_DB
	p.play()
	_fade(p, def.volume_db, crossfade)
	if old.playing:
		_fade(old, SILENT_DB, crossfade, true)


## Plays a one-shot cue over silence, then starts `then` (if any).
func play_sting(def: MusicDef, then: MusicDef = null) -> void:
	if def == null:
		play_loop(then)
		return
	sting = def
	queued = then
	current = null
	for p in _loops:
		if p.playing:
			_fade(p, SILENT_DB, 0.25, true)
	_sting_player.stream = _prepare(def)
	_sting_player.volume_db = def.volume_db
	_sting_player.play()


func duck() -> void:
	duck_left = DUCK_TIME
	AudioServer.set_bus_volume_db(ensure_bus(), DUCK_DB)


func _prepare(def: MusicDef) -> AudioStream:
	var s := def.stream
	if s is AudioStreamOggVorbis:
		(s as AudioStreamOggVorbis).loop = def.is_loop()
		(s as AudioStreamOggVorbis).loop_offset = def.loop_offset
	elif s is AudioStreamWAV:
		(s as AudioStreamWAV).loop_mode = AudioStreamWAV.LOOP_FORWARD if def.is_loop() else AudioStreamWAV.LOOP_DISABLED
	return s


func _fade(p: AudioStreamPlayer, db: float, seconds: float, stop_after: bool = false) -> void:
	var old: Tween = _tweens.get(p)
	if old != null and old.is_valid():
		old.kill()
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
			play_loop(_cue(&"title"))
		"draft":
			play_loop(_cue(&"draft"))


func _on_sector_started(_index: int, _total: int, _stage_name: String) -> void:
	play_loop(stage_music())


func _on_boss_warning(_boss_name: String) -> void:
	play_sting(_cue(&"boss_warning"), boss_music())


func _on_boss_spawned(_boss_name: String) -> void:
	play_loop(boss_music())


func _on_sector_cleared(_index: int) -> void:
	play_sting(_cue(&"stage_clear"), _cue(&"draft"))


func _on_run_ended(won: bool, _stats: Dictionary) -> void:
	if won:
		play_sting(_cue(&"victory"), _cue(&"title"))
	else:
		play_sting(_cue(&"game_over_sting"), _cue(&"game_over"))


func _on_player_died(_position: Vector2, _lives_left: int) -> void:
	duck()
