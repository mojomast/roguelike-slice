class_name AudioDirector
extends Node
## Plays named sound hooks. Most hooks are requested by VfxDef "sound"
## blocks through EventBus.sound_requested, so an effect and its sound live
## in one data file; run/UI events are mapped here. Legacy hooks ship a
## rendered res://assets/audio/<hook>.ogg (tools/sfx/render_sfx.py); the
## SfxSynth blips in _build_streams() are the fallback when a file is missing.
##
## Mixing: players sit on the "SFX" bus (created at runtime, volume from
## Settings). SfxMix holds the legacy per-hook mix while one VoiceBudget
## admits, coalesces and prioritises every request.

const POOL_SIZE := 24
const OVERRIDE_DIR := "res://assets/audio"
const FINALE_RECIPES := [&"mirror_engine", &"solar_lance", &"graviton_well"]
const WEAVE_ACCENTS := {
	"split": "split", "bounce": "ricochet", "pierce": "pierce",
	"chain": "chain", "homing": "homing", "return": "returning",
}
## Default minimum seconds between two plays of the same hook; SfxMix.MIN_GAP
## overrides it per hook.
const MIN_GAP := SfxMix.DEFAULT_GAP

## DuckPlanner channel per hook. Hooks missing from the table are ordinary SFX.
const HOOK_CHANNEL := {
	"player_die": "voice",
	"win": "voice",
	"lose": "voice",
	"new_best": "voice",
	"discovery": "voice",
	"boss_warning": "boss_stinger",
	"boss_phase": "boss_stinger",
}
## Request priority per hook; only cues at or above DuckPlanner's duck threshold
## (50) lower the music. Hooks missing from the table are priority 0.
const HOOK_PRIORITY := {
	"player_die": 90,
	"win": 80,
	"lose": 80,
	"new_best": 70,
	"discovery": 60,
	"boss_warning": 70,
	"boss_phase": 70,
}
const DEFAULT_CHANNEL := "sfx"
const DEFAULT_PRIORITY := 0

var _streams: Dictionary = {}
## WAV-backed authored profile cues live outside the legacy OGG _streams map
## so hook_names()/test_sfx_bank and VoiceBudgetProbe.HOOK_TIERS stay legacy-only.
var _profile_streams: Dictionary = {}
var _weapon_profiles := WeaponAudioProfile.new()
var _weapon := WeaponAudioRuntime.new()
var _loop_slot := -1
var _profile_owned_hooks: Dictionary = {}
## Audio-owned accepted-play counters for deterministic variation selection.
var profile_plays := 0
var last_profile_variation := 0
var last_profile_layer: StringName = &""
## Lifecycle boundary state: rack announcements are display refreshes, not swap
## facts; only an actual active-slot transition retires owned profile voices.
var _rack_slot_initialized := false
var _rack_active_slot := -1
var _tunnel_phase := false
var _pool: Array[AudioStreamPlayer] = []
## Per pool slot: hook name, start order and end time (seconds) of its voice.
## Tracked here rather than read from the player so caps hold without an
## audio device (headless runs use the dummy driver).
var _voice_hook: PackedStringArray = PackedStringArray()
var _voice_order: PackedInt64Array = PackedInt64Array()
var _voice_end: PackedFloat64Array = PackedFloat64Array()
var _voice_budget_id: PackedInt64Array = PackedInt64Array()
var _fade_tweens: Array[Tween] = []
var _voice_budget := VoiceBudgetProbe.TrackedBudget.new()
var _last_played: Dictionary = {}
## Cosmetic only: audio never feeds gameplay, so it may use its own RNG.
var _rng := RandomNumberGenerator.new()
## Music ducking and per-channel voice caps; its clock only advances in _process.
var _duck: DuckPlanner = DuckPlanner.new()
var _duck_now := 0.0
## Music bus gain offset currently applied by _duck, in dB.
var _music_offset_db := 0.0
var plays := 0
## Pitch scale of the most recent play (after jitter), for tests and tools.
var last_pitch := 1.0
var _phrase := BalletNotes.new()
var _drive_active := false
var _drive_ready := false
var _weave_ids := PackedStringArray()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	SfxMix.ensure_bus()
	Settings.instance().apply_audio()
	_rng.seed = 0x5F7
	_voice_hook.resize(POOL_SIZE)
	_voice_order.resize(POOL_SIZE)
	_voice_end.resize(POOL_SIZE)
	_voice_budget_id.resize(POOL_SIZE)
	_fade_tweens.resize(POOL_SIZE)
	for i in POOL_SIZE:
		var p := AudioStreamPlayer.new()
		p.bus = SfxMix.BUS
		add_child(p)
		_pool.append(p)
		_voice_end[i] = -1.0
	_build_streams()
	_connect_events()


func _process(delta: float) -> void:
	if delta <= 0.0:
		return
	_duck_now += delta
	if not get_tree().paused:
		_phrase.advance(delta)
	_duck.step(delta)
	_apply_duck_db(_duck.target_music_db(_duck_now))


## Moves the music bus by the planner's current gain offset, leaving whatever
## base level MusicDirector set intact (the default mix writes nothing).
func _apply_duck_db(want: float) -> void:
	if want == _music_offset_db:
		return
	var idx := MusicDirector.ensure_bus()
	AudioServer.set_bus_volume_db(idx, AudioServer.get_bus_volume_db(idx) + want - _music_offset_db)
	_music_offset_db = want


static func hook_names() -> Array[String]:
	return ["shot", "laser", "rail", "zap", "missile", "hit", "armor", "explode_small", "explode_big",
		"capsule", "power_up", "shield_hit", "player_die", "graze", "cancel", "offer", "pick", "win",
		"lose", "start", "boss_warning", "boss_phase",
		# SPP-2: fusion payloads, meta progression and UI.
		"fusion_absorb", "fusion_ignite", "fusion_overload", "ricochet", "shard", "lance", "crit", "blast",
		"wave_ring", "essence", "discovery", "elite", "new_best", "ui_move", "ui_confirm"]


func has_hook(hook: String) -> bool:
	return _streams.has(hook) or _profile_streams.has(hook)


## The stream a hook plays (rendered file, else synth fallback), or null.
func stream_for(hook: String) -> AudioStream:
	if _streams.has(hook):
		return _streams.get(hook)
	if _profile_streams.has(hook):
		var cue: Dictionary = _profile_streams[hook] as Dictionary
		var rows: Array = cue.get("variations", []) as Array
		if not rows.is_empty():
			var first: Dictionary = rows[0] as Dictionary
			return first.get("stream") as AudioStream
	return null


static func hook_channel(hook: String) -> String:
	return String(HOOK_CHANNEL.get(hook, DEFAULT_CHANNEL))


static func hook_priority(hook: String) -> int:
	return int(HOOK_PRIORITY.get(hook, DEFAULT_PRIORITY))


## Plays a hook. Unknown hooks are ignored with a warning, never an error.
func play(hook: String, pitch: float = 1.0, volume_db: float = 0.0) -> void:
	play_at_time(hook, _duck_now, pitch, volume_db)


## play() with an explicit clock in seconds, so tests can step time.
## Returns false when the hook is unknown or throttled.
func play_at_time(hook: String, now: float, pitch: float = 1.0, volume_db: float = 0.0) -> bool:
	if hook == "":
		return false
	if _profile_streams.has(hook):
		return _play_profile_at_time(hook, now, pitch, volume_db)
	var stream: AudioStream = _streams.get(hook)
	if stream == null:
		push_warning("Unknown sound hook: %s" % hook)
		return false
	if now - float(_last_played.get(hook, -1000.0)) < SfxMix.min_gap(hook):
		return false
	if now > _duck_now:
		_duck_now = now
		_duck.target_music_db(_duck_now)
	var length_s := stream.get_length() / maxf(pitch, 0.25)
	var duck_voices_before: Array[DuckPlanner.Voice] = _duck._voices.duplicate()
	if not _duck.request(hook_channel(hook), hook_priority(hook), _duck_now, length_s):
		return false
	var decision := _voice_budget.request(hook, VoiceBudgetProbe.tier_for(hook), now, hook, length_s)
	if not bool(decision["play"]):
		_duck._voices = duck_voices_before
		return false
	_last_played[hook] = now
	var voice_id := int(decision["voice_id"])
	var stolen_slot := _slot_for_budget_id(int(decision["steal_voice_id"]))
	if stolen_slot >= 0:
		_retire_slot(stolen_slot, now)
	var slot := _pick_slot(hook, now, stolen_slot)
	if _voice_end[slot] > now:
		_retire_slot(slot, now)
	last_pitch = jittered_pitch(hook, pitch)
	var volume := SfxMix.BASE_DB + SfxMix.gain_db(hook) + volume_db
	_voice_budget_id[slot] = voice_id
	_voice_hook[slot] = hook
	_voice_order[slot] = plays
	_voice_end[slot] = now + stream.get_length() / last_pitch
	# A slowed legacy hook must not leave an apparently free budget voice
	# while all physical slots are still occupied (including warnings).
	_voice_budget._voice_by_id(voice_id).ends_at = _voice_end[slot]
	_start_voice(slot, voice_id, stream, last_pitch, volume)
	plays += 1
	return true


func play_weapon_layer(recipe: String, layer: String, pitch: float = 1.0,
		variation: int = 0, tier: int = 0) -> bool:
	var hook := _weapon.bank.hook_for(recipe, layer)
	if not _weapon.bank.layers.has(hook):
		return false
	return _play_profile_at_time(hook, _duck_now, pitch, 0.0, variation, tier)


## Authored WAV-backed semantic/profile layer. Variation selection is a
## deterministic audio-owned hash over accepted-play sequence (no RNG draw);
## pitch is preserved exactly (capture perfect 1.15 / normal 1.0).
func _play_profile_at_time(hook: String, now: float, pitch: float, volume_db: float,
		variation: int = 0, tier: int = 0) -> bool:
	var cue: Dictionary = _weapon.bank.layers[hook]
	var sustain := bool(cue.loop)
	if sustain and (_loop_slot >= 0 or _weapon.stage != 2 or _weapon.build.is_empty()):
		return false
	var layer_name: StringName = StringName(String(cue.get("layer", &"")))
	var layer_key: String = String(layer_name)
	if now - float(_last_played.get(hook, -1000.0)) < SfxMix.authored_layer_min_gap(layer_key):
		return false
	if now > _duck_now:
		_duck_now = now
		_duck.target_music_db(_duck_now)
	var rows: Array = cue.get("variations", []) as Array
	if rows.is_empty():
		return false
	var variation_index: int = _profile_variation_index(hook, rows.size())
	if variation > 0:
		variation_index = variation - 1
		if variation_index >= rows.size() or int(rows[variation_index].variation) != variation:
			return false
	var row: Dictionary = rows[variation_index] as Dictionary
	var stream: AudioStream = row.get("stream") as AudioStream
	if stream == null:
		return false
	var length_s := stream.get_length() / clampf(pitch, VoiceBudget.MIN_PITCH, VoiceBudget.MAX_PITCH)
	var duck_voices_before: Array[DuckPlanner.Voice] = _duck._voices.duplicate()
	if not _duck.request(hook_channel(hook), hook_priority(hook), _duck_now, length_s):
		return false
	if tier == 0:
		tier = SfxMix.authored_layer_tier(layer_key)
	var decision := _voice_budget.request(hook, tier, now, hook, INF if sustain else length_s)
	if not bool(decision["play"]):
		_duck._voices = duck_voices_before
		return false
	_last_played[hook] = now
	var voice_id: int = int(decision["voice_id"])
	var stolen_slot: int = _slot_for_budget_id(int(decision["steal_voice_id"]))
	if stolen_slot >= 0:
		_retire_slot(stolen_slot, now)
	var cap: int = SfxMix.authored_layer_max_voices(layer_key)
	var slot: int = _pick_slot(hook, now, stolen_slot, cap)
	if _voice_end[slot] > now:
		_retire_slot(slot, now)
	last_pitch = clampf(pitch, VoiceBudget.MIN_PITCH, VoiceBudget.MAX_PITCH)
	last_profile_variation = int(row.get("variation", 1))
	last_profile_layer = layer_name
	profile_plays += 1
	var volume: float = SfxMix.BASE_DB + SfxMix.authored_layer_gain_db(layer_key) + volume_db
	_voice_budget_id[slot] = voice_id
	_voice_hook[slot] = hook
	_voice_order[slot] = plays
	_voice_end[slot] = INF if sustain else now + length_s
	if sustain:
		_loop_slot = slot
		# Last among equal-tier steal candidates; warnings can still evict it.
		_voice_budget._voice_by_id(voice_id).order = 0x7fffffffffffffff
	_profile_owned_hooks[hook] = true
	_start_voice(slot, voice_id, stream, last_pitch, volume)
	plays += 1
	return true


func _profile_variation_index(hook: String, count: int) -> int:
	if count <= 1:
		return 0
	var value: int = 2166136261
	var key: String = "%d|%d|%s" % [0x5F7, profile_plays, hook]
	for byte in key.to_utf8_buffer():
		value = ((value ^ int(byte)) * 16777619) & 0xFFFFFFFF
	return int(value % count)


## Requested pitch with the hook's cosmetic spread, clamped to what a player accepts.
func jittered_pitch(hook: String, pitch: float) -> float:
	if _profile_streams.has(hook):
		return clampf(pitch, VoiceBudget.MIN_PITCH, VoiceBudget.MAX_PITCH)
	return _voice_budget.varied_pitch(_rng, pitch, SfxMix.pitch_jitter(hook))


## Voices of `hook` still sounding at `now` (seconds, same clock as play_at_time).
func active_voices(hook: String, now: float) -> int:
	var n := 0
	for i in POOL_SIZE:
		if _voice_hook[i] == hook and _voice_end[i] > now:
			n += 1
	return n


## A slot for a new voice: the hook's oldest voice once it is at its cap,
## else a free slot, a budget-stolen slot, or the oldest voice of any hook.
func _pick_slot(hook: String, now: float, stolen_slot: int = -1, voice_cap: int = -1) -> int:
	var own := 0
	var own_oldest := -1
	var free := -1
	var fading := -1
	var oldest := 0
	for i in POOL_SIZE:
		var busy := _voice_end[i] > now
		var fade: Tween = _fade_tweens[i]
		var is_fading := fade != null and fade.is_running()
		if busy and _voice_hook[i] == hook:
			own += 1
			if own_oldest < 0 or _voice_order[i] < _voice_order[own_oldest]:
				own_oldest = i
		elif not busy:
			if is_fading and fading < 0:
				fading = i
			elif not is_fading and free < 0:
				free = i
		if _voice_order[i] < _voice_order[oldest]:
			oldest = i
	var cap: int = voice_cap if voice_cap >= 0 else SfxMix.max_voices(hook)
	if own >= cap and own_oldest >= 0:
		return own_oldest
	if free >= 0:
		return free
	if stolen_slot >= 0:
		return stolen_slot
	return fading if fading >= 0 else oldest


func _slot_for_budget_id(voice_id: int) -> int:
	for i in POOL_SIZE:
		if _voice_budget_id[i] == voice_id and voice_id > 0:
			return i
	return -1


func _retire_slot(slot: int, now: float) -> void:
	if slot == _loop_slot:
		_loop_slot = -1
	var voice_id := _voice_budget_id[slot]
	if voice_id > 0:
		_voice_budget.release(voice_id, now)
	_voice_budget_id[slot] = 0
	_voice_hook[slot] = ""
	_voice_end[slot] = now
	var previous: Tween = _fade_tweens[slot]
	if previous != null and previous.is_valid():
		previous.kill()
	if _pool[slot].is_inside_tree():
		_fade_tweens[slot] = SfxMix.fade_out(_pool[slot])
	else:
		_pool[slot].stop()


func _start_voice(slot: int, voice_id: int, stream: AudioStream, pitch: float, volume_db: float) -> void:
	var fade: Tween = _fade_tweens[slot]
	if fade != null and fade.is_running():
		fade.tween_callback(_write_voice.bind(slot, voice_id, stream, pitch, volume_db))
	else:
		_write_voice(slot, voice_id, stream, pitch, volume_db)


func _write_voice(slot: int, voice_id: int, stream: AudioStream, pitch: float, volume_db: float) -> void:
	if _voice_budget_id[slot] != voice_id:
		return
	_fade_tweens[slot] = null
	var p := _pool[slot]
	p.stream = stream
	p.pitch_scale = pitch
	p.volume_db = volume_db
	p.play()


func _build_streams() -> void:
	var c5 := 523.25
	_streams = {
		"shot": SfxSynth.make([[0.0, 1400.0, 700.0, 0.05]], "square", 0.12),
		"laser": SfxSynth.make([[0.0, 900.0, 1100.0, 0.08]], "saw", 0.08, 0.1),
		"rail": SfxSynth.make([[0.0, 2400.0, 120.0, 0.35]], "saw", 0.35, 0.4),
		"zap": SfxSynth.make([[0.0, 1800.0, 400.0, 0.12]], "square", 0.2, 0.6),
		"missile": SfxSynth.make([[0.0, 300.0, 600.0, 0.18]], "saw", 0.15, 0.5),
		"hit": SfxSynth.make([[0.0, 900.0, 500.0, 0.04]], "square", 0.12),
		"armor": SfxSynth.make([[0.0, 2200.0, 1800.0, 0.05]], "tri", 0.12),
		"explode_small": SfxSynth.make([[0.0, 220.0, 50.0, 0.25]], "square", 0.3, 0.7),
		"explode_big": SfxSynth.make([[0.0, 140.0, 25.0, 0.7]], "saw", 0.5, 0.9),
		"capsule": SfxSynth.make([[0.0, c5, c5 * 1.5, 0.1]], "tri", 0.3),
		"power_up": SfxSynth.make([[0.0, c5, c5, 0.08], [0.07, c5 * 1.26, c5 * 1.26, 0.08], [0.14, c5 * 1.5, c5 * 1.5, 0.08], [0.21, c5 * 2.0, c5 * 2.0, 0.2]], "square", 0.22),
		"shield_hit": SfxSynth.make([[0.0, 600.0, 1200.0, 0.15]], "sine", 0.35),
		"player_die": SfxSynth.make([[0.0, 500.0, 40.0, 0.9]], "saw", 0.45, 0.6),
		"graze": SfxSynth.make([[0.0, 3000.0, 3200.0, 0.02]], "sine", 0.08),
		"cancel": SfxSynth.make([[0.0, 1200.0, 2400.0, 0.2]], "sine", 0.2),
		"offer": SfxSynth.make([[0.0, 200.0, 900.0, 0.3]], "sine", 0.25, 0.6),
		"pick": SfxSynth.make([[0.0, 660.0, 990.0, 0.12]], "sine", 0.4),
		"win": SfxSynth.make([[0.0, c5, c5, 0.15], [0.15, c5 * 1.26, c5 * 1.26, 0.15], [0.3, c5 * 1.5, c5 * 1.5, 0.15], [0.45, c5 * 2.0, c5 * 2.0, 0.5]], "tri", 0.4),
		"lose": SfxSynth.make([[0.0, 220.0, 110.0, 0.8]], "tri", 0.4),
		"start": SfxSynth.make([[0.0, 300.0, 900.0, 0.25]], "sine", 0.35),
		"boss_warning": SfxSynth.make([[0.0, 440.0, 440.0, 0.25], [0.35, 440.0, 440.0, 0.25], [0.7, 440.0, 440.0, 0.25]], "square", 0.25),
		"boss_phase": SfxSynth.make([[0.0, 160.0, 640.0, 0.5]], "saw", 0.35, 0.3),
		# Fallbacks only: tools/sfx renders the real versions into assets/audio.
		"fusion_absorb": SfxSynth.make([[0.0, 1200.0, 300.0, 0.25]], "sine", 0.3),
		"fusion_ignite": SfxSynth.make([[0.0, 200.0, 800.0, 0.4]], "saw", 0.3, 0.2),
		"fusion_overload": SfxSynth.make([[0.0, 90.0, 900.0, 0.7]], "saw", 0.4, 0.4),
		"ricochet": SfxSynth.make([[0.0, 2600.0, 1800.0, 0.06]], "tri", 0.12),
		"shard": SfxSynth.make([[0.0, 3200.0, 2200.0, 0.04]], "square", 0.08),
		"lance": SfxSynth.make([[0.0, 1400.0, 2200.0, 0.1]], "saw", 0.1, 0.1),
		"crit": SfxSynth.make([[0.0, 1800.0, 200.0, 0.2]], "square", 0.25, 0.3),
		"blast": SfxSynth.make([[0.0, 260.0, 60.0, 0.2]], "square", 0.25, 0.7),
		"wave_ring": SfxSynth.make([[0.0, 500.0, 900.0, 0.2]], "sine", 0.18),
		"essence": SfxSynth.make([[0.0, c5 * 2.0, c5 * 3.0, 0.15]], "tri", 0.3),
		"discovery": SfxSynth.make([[0.0, c5, c5, 0.1], [0.1, c5 * 1.5, c5 * 1.5, 0.1], [0.2, c5 * 2.0, c5 * 2.0, 0.3]], "tri", 0.35),
		"elite": SfxSynth.make([[0.0, 300.0, 600.0, 0.3]], "saw", 0.2, 0.2),
		"new_best": SfxSynth.make([[0.0, c5 * 1.5, c5 * 1.5, 0.1], [0.12, c5 * 2.0, c5 * 2.0, 0.4]], "square", 0.25),
		"ui_move": SfxSynth.make([[0.0, 900.0, 1000.0, 0.03]], "square", 0.08),
		"ui_confirm": SfxSynth.make([[0.0, 700.0, 1400.0, 0.08]], "square", 0.15),
		# One voice per chord; no scheduled notes or per-graze players.
		"ballet_chime": SfxSynth.make([[0.0, 784.0, 784.0, 0.1], [0.06, 1046.5, 1046.5, 0.16]], "tri", 0.18),
		"drive_ready": SfxSynth.make([[0.0, c5, c5, 0.13], [0.09, 784.0, 784.0, 0.21]], "sine", 0.24),
		"drive_start": SfxSynth.make([[0.0, 130.8, 523.25, 0.26], [0.09, 392.0, 784.0, 0.24], [0.21, 1046.5, 1046.5, 0.22]], "tri", 0.31),
		"drive_finish": SfxSynth.make([[0.0, 784.0, 784.0, 0.13], [0.1, c5, c5, 0.28], [0.12, 261.63, 261.63, 0.32]], "tri", 0.24),
		# Typing mode cues are synth-only: no rendered override ships for them.
		"typing_letter_ok": SfxSynth.make([[0.0, 900.0, 1400.0, 0.05]], "tri", 0.22),
		"typing_mistake": SfxSynth.make([[0.0, 180.0, 120.0, 0.12]], "saw", 0.25, 0.2),
		"typing_word_done": SfxSynth.make([[0.0, c5 * 1.5, c5 * 1.5, 0.18]], "tri", 0.3),
		"typing_phrase_done": SfxSynth.make([[0.0, c5 * 1.5, c5 * 1.5, 0.1], [0.1, c5 * 2.0, c5 * 2.0, 0.2]], "tri", 0.32),
		"typing_combo_tier": SfxSynth.make([[0.0, 300.0, 1200.0, 0.25]], "saw", 0.28, 0.15),
	}
	for hook in hook_names():
		for ext in ["ogg", "wav"]:
			var path := "%s/%s.%s" % [OVERRIDE_DIR, hook, ext]
			if ResourceLoader.exists(path):
				_streams[hook] = load(path)
				break
	for recipe: StringName in FINALE_RECIPES:
		_load_weapon_layer("finish_" + String(recipe), String(recipe), "release")
	for recipe: String in WEAVE_ACCENTS.values():
		_load_weapon_layer("weave_" + recipe, recipe, "accent")
	# The dedicated volley has no archetype. Give its ready edges one shared timbre.
	_streams["charge_threshold"] = _streams["drive_ready"]
	_load_weapon_layer("charge_threshold", "solar_lance", "charge_threshold")
	_build_profile_streams()


func _load_weapon_layer(hook: String, recipe: String, layer: String) -> void:
	var path := "%s/weapons/%s__%s__v1.wav" % [OVERRIDE_DIR, recipe, layer]
	if ResourceLoader.exists(path):
		_streams[hook] = load(path)


func _build_profile_streams() -> void:
	_profile_streams.clear()
	_weapon.bank.load_layers()
	for archetype_id: StringName in WeaponAudioProfile.ARCHETYPE_IDS:
		_weapon_profiles.profile_for(archetype_id)
	for hook: StringName in WeaponAudioProfile.semantic_hooks():
		_profile_streams[String(hook)] = _weapon.bank.layers[String(hook)]


func _exit_tree() -> void:
	retire_archetype_audio(&"close")


func stop_weapon_loop() -> void:
	if _loop_slot >= 0:
		_retire_slot(_loop_slot, _duck_now)


func retire_archetype_audio(reason: StringName = &"close") -> void:
	_weapon.retire(reason)
	if _voice_hook.size() < POOL_SIZE:
		return
	var now: float = _duck_now
	for i in POOL_SIZE:
		var hook: String = String(_voice_hook[i])
		if _profile_owned_hooks.has(hook) and _voice_end[i] > now:
			_retire_slot(i, now)
	for hook: String in _profile_owned_hooks:
		_last_played.erase(hook)
	_profile_owned_hooks.clear()


func owned_profile_voice_count(now: float) -> int:
	if _voice_hook.size() < POOL_SIZE:
		return 0
	var count := 0
	for i in POOL_SIZE:
		var hook: String = String(_voice_hook[i])
		if _profile_owned_hooks.has(hook) and _voice_end[i] > now:
			count += 1
	return count


func owned_loop_count() -> int:
	return int(_loop_slot >= 0)


func profile_hook_names() -> Array[String]:
	var out: Array[String] = []
	for raw_hook: Variant in _profile_streams.keys():
		out.append(String(raw_hook))
	out.sort()
	return out


func resolve_weapon_profile(archetype_id: StringName, signature: String = "", revision: int = 0) -> Dictionary:
	return _weapon_profiles.profile_for(archetype_id, signature, revision)


func weapon_profile_cache_size() -> int:
	return _weapon_profiles.cache_size()


func _connect_events() -> void:
	EventBus.weapon_audio_requested.connect(func(cue: Dictionary) -> void: _weapon.receive(self, cue))
	EventBus.sound_requested.connect(func(hook: String, pitch: float) -> void: play(hook, pitch))
	EventBus.pickup_collected.connect(func(_id: StringName, _at: Vector2) -> void: play("capsule"))
	EventBus.upgrades_offered.connect(func(_o: Array) -> void: play("offer"))
	EventBus.upgrade_chosen.connect(func(_id: StringName) -> void: play("pick"))
	EventBus.run_started.connect(func(_s: int) -> void: play("start"))
	EventBus.run_ended.connect(func(won: bool, _st: Dictionary) -> void: play("win" if won else "lose"))
	EventBus.boss_warning.connect(func(_n: String) -> void: play("boss_warning"))
	EventBus.run_started.connect(func(_seed: int) -> void:
		_weave_ids.clear()
		_phrase = BalletNotes.new()
		_drive_active = false
		_drive_ready = false
		_rack_slot_initialized = false
		_rack_active_slot = -1
		_tunnel_phase = false)
	EventBus.player_died.connect(func(_at: Vector2, _lives: int) -> void: _phrase.advance(BalletNotes.REST))
	EventBus.grazed.connect(func(_p: Vector2, total: int) -> void:
		var pitch := _phrase.graze(total)
		if _phrase.milestone():
			play("ballet_chime")
		else:
			play("graze", pitch, -4.0))
	EventBus.overdrive_changed.connect(_on_drive)
	EventBus.overdrive_finished.connect(func(_at: Vector2, count: int, kind: StringName) -> void:
		_drive_active = false
		var pitch := 1.5 if count >= 30 else 1.0
		if not _weapon.build.is_empty():
			_weapon.finale(self, _weapon.build.family, pitch)
			return
		if _duck_now - _weapon.finale_time <= VoiceBudget.DEFAULT_COALESCE_WINDOW_S:
			return
		var hook := "finish_" + String(kind)
		if play_at_time(hook if has_hook(hook) else "drive_finish", _duck_now, pitch):
			_weapon.finale_time = _duck_now)
	EventBus.weave_changed.connect(_on_weave)
	EventBus.fusion_discovered.connect(func(_id: StringName) -> void: play("discovery"))
	EventBus.essence_infused.connect(func(_id: StringName, _pos: Vector2) -> void: play("essence"))
	EventBus.new_best.connect(func(_score: int, _mode: String) -> void: play("new_best"))
	EventBus.elite_spawned.connect(func(_pos: Vector2) -> void: play("elite"))
	# Typing mode: its cues are synthesised here rather than shipped as files.
	EventBus.typing_letter.connect(func(_target: int, index: int, _ch: String) -> void:
		play("typing_letter_ok", 1.0 + clampf(float(index) * 0.03, 0.0, 0.3)))
	EventBus.typing_mistake.connect(func(_target: int, _expected: String, _got: String) -> void:
		play("typing_mistake"))
	EventBus.typing_word_completed.connect(func(_target: int, _word: String, _chips: int, _at: Vector2) -> void:
		play("typing_word_done"))
	EventBus.typing_phrase_completed.connect(func(_phrase: int, _text: String) -> void:
		play("typing_phrase_done"))
	EventBus.typing_combo_changed.connect(func(_combo: int, tier: int) -> void:
		play("typing_combo_tier", 1.0 + clampf(float(tier) * 0.03, 0.0, 0.15)))
	EventBus.weapon_rack_changed.connect(_on_weapon_rack_changed)
	EventBus.pause_toggled.connect(func(paused: bool) -> void:
		_weapon.paused = paused
		if paused:
			retire_archetype_audio(&"pause"))
	EventBus.prompt_open_changed.connect(func(open: bool) -> void:
		_weapon.modal = open
		if open:
			retire_archetype_audio(&"modal"))
	EventBus.typing_segment_started.connect(func(_segment_id: StringName) -> void:
		_weapon.typing = true
		retire_archetype_audio(&"typing"))
	EventBus.typing_segment_ended.connect(func(_id: StringName, _stats: Dictionary) -> void:
		_weapon.typing = false)
	EventBus.tunnel_camera_changed.connect(_on_tunnel_camera_changed)
	EventBus.run_started.connect(func(_seed: int) -> void:
		retire_archetype_audio(&"run_start"))
	EventBus.run_ended.connect(func(_won: bool, _stats: Dictionary) -> void:
		retire_archetype_audio(&"run_end"))
	EventBus.player_died.connect(func(_at: Vector2, _lives: int) -> void:
		retire_archetype_audio(&"death"))
	EventBus.sector_cleared.connect(func(_sector: int) -> void:
		retire_archetype_audio(&"sector_clear"))


func _on_weapon_rack_changed(active: int, _slot_a: String, _slot_b: String,
		_flash: float) -> void:
	if not _weapon.build.is_empty():
		_rack_slot_initialized = true
		_rack_active_slot = int(_weapon.build.slot)
	if not _rack_slot_initialized:
		_rack_slot_initialized = true
		_rack_active_slot = active
		return
	if active == _rack_active_slot:
		return
	_rack_active_slot = active
	retire_archetype_audio(&"swap")
	if active >= 0 and active < _weapon.installed.size():
		_weapon.build = _weapon.installed[active]


func _on_tunnel_camera_changed(blend: float, _reduced: bool) -> void:
	var in_tunnel: bool = blend > 0.0
	if in_tunnel == _tunnel_phase:
		return
	_tunnel_phase = in_tunnel
	retire_archetype_audio(&"tunnel" if in_tunnel else &"tunnel_return")


func _on_weave(_summary: String, ids: PackedStringArray, _combo: StringName) -> void:
	# A whole build can change at once. Accent only the first newly added behavior.
	for id: String in ids:
		if WEAVE_ACCENTS.has(id) and not _weave_ids.has(id):
			var hook := "weave_" + String(WEAVE_ACCENTS[id])
			if has_hook(hook):
				play(hook)
				break
	_weave_ids = ids.duplicate()


func _on_drive(energy: int, ticks: int, _count: int) -> void:
	var ready_now := energy >= 100 and ticks <= 0
	if ticks > 0 and not _drive_active:
		play("drive_start")
	elif ready_now and not _drive_ready:
		play("drive_ready")
	_drive_active = ticks > 0
	_drive_ready = ready_now
