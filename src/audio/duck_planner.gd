class_name DuckPlanner
extends RefCounted
## Standalone ducking and voice-limit planner for the audio mix.
##
## Deliberately free of AudioServer and Node dependencies: the mixer feeds it
## requests and a per-frame step, then applies target_music_db() to the music
## bus. All times are seconds on the caller's clock, so tests are deterministic.

## Music sits at unity unless a high-priority cue is playing.
const UNITY_DB := 0.0
## How far the music bus drops under a high-priority cue.
const DUCK_DB := -9.0
## Time to reach the ducked level after a high-priority request.
const ATTACK_S := 0.08
## Time to return to unity after the last high-priority cue expires.
const RELEASE_S := 0.4
## Voices allowed on a channel that has no explicit entry.
const DEFAULT_MAX_VOICES := 4
## Requests at or above this priority duck the music.
const DUCK_MIN_PRIORITY := 50

## Per-channel simultaneous voice caps. A request only steals a slot when it
## is at least as important as the quietest voice on that channel.
const MAX_VOICES := {
	"voice": 3,
	"boss_stinger": 2,
	"sfx": 4,
}


class Voice:
	var channel: String
	var priority: int
	var ends_at: float

	func _init(p_channel: String, p_priority: int, p_ends_at: float) -> void:
		channel = p_channel
		priority = p_priority
		ends_at = p_ends_at


var _voices: Array[Voice] = []
var _now_s := 0.0
var _music_db := UNITY_DB


static func max_voices(channel: String) -> int:
	return int(MAX_VOICES.get(channel, DEFAULT_MAX_VOICES))


## Admit a cue for `length_s` seconds. Returns false only when the channel is
## full and every playing voice is strictly more important than this request.
func request(channel: String, priority: int, now_s: float, length_s: float) -> bool:
	prune(now_s)
	var cap := max_voices(channel)
	var playing: Array[Voice] = _voices_on(channel)
	if playing.size() >= cap:
		var victim: Voice = playing[0]
		for voice in playing:
			if voice.priority < victim.priority:
				victim = voice
			elif voice.priority == victim.priority and voice.ends_at < victim.ends_at:
				victim = voice
		if priority < victim.priority:
			return false
		_voices.erase(victim)
	_voices.append(Voice.new(channel, priority, now_s + maxf(length_s, 0.0)))
	return true


## Current smoothed music gain in dB. The timeline only advances in step().
func target_music_db(now_s: float) -> float:
	if now_s > _now_s:
		_now_s = now_s
		prune(_now_s)
	return _music_db


func active_count(channel: String, now_s: float) -> int:
	prune(now_s)
	return _voices_on(channel).size()


## Advance the smoothing clock. Attack when a high-priority cue is live,
## release toward unity once the last one has expired.
func step(dt: float) -> void:
	if dt <= 0.0:
		return
	_now_s += dt
	prune(_now_s)
	var desired := DUCK_DB if _high_priority_active() else UNITY_DB
	var span := absf(UNITY_DB - DUCK_DB)
	var rate := span / ATTACK_S if desired < UNITY_DB else span / RELEASE_S
	if _music_db > desired:
		_music_db = maxf(desired, _music_db - rate * dt)
	elif _music_db < desired:
		_music_db = minf(desired, _music_db + rate * dt)


func prune(now_s: float) -> void:
	var kept: Array[Voice] = []
	for voice in _voices:
		if voice.ends_at > now_s:
			kept.append(voice)
	_voices = kept


func _voices_on(channel: String) -> Array[Voice]:
	var out: Array[Voice] = []
	for voice in _voices:
		if voice.channel == channel:
			out.append(voice)
	return out


func _high_priority_active() -> bool:
	for voice in _voices:
		if voice.priority >= DUCK_MIN_PRIORITY:
			return true
	return false
