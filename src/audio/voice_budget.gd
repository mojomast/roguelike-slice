class_name VoiceBudget
extends RefCounted
## Pure voice-budget and coalescing planner for the audio mix.
##
## Standalone: no AudioServer, Node or Engine clock dependencies. The mixer
## feeds it requests with an explicit time in seconds, then applies the
## decision (play, steal an old voice, or skip). Priorities run from tier 1
## (most critical) to tier 7 (cosmetic). Lower-priority voices are stolen
## first; tier 1 and 2 voices are never stolen.

const TIER_CRITICAL_WARNING := 1
const TIER_PLAYER_DAMAGE := 2
const TIER_REWARD := 3
const TIER_WEAPON_IDENTITY := 4
const TIER_MODIFIER := 5
const TIER_ROUTINE_IMPACT := 6
const TIER_COSMETIC := 7

const MIN_TIER := TIER_CRITICAL_WARNING
const MAX_TIER := TIER_COSMETIC
## Voices at or above this priority (numerically at or below) are protected.
const PROTECTED_MAX_TIER := TIER_PLAYER_DAMAGE

## Maximum simultaneous voices across all tiers.
const DEFAULT_MAX_VOICES := 24
## Repeated requests of the same key inside this window fold into one voice.
const DEFAULT_COALESCE_WINDOW_S := 0.04
## Default lifetime for a voice when the caller does not supply a length.
const DEFAULT_VOICE_S := 0.2
## Default pitch spread for cosmetic variation.
const DEFAULT_PITCH_JITTER := 0.06
## Tolerance so an exact window boundary survives binary float subtraction.
const TIME_EPSILON := 1e-6
const MIN_PITCH := 0.25
const MAX_PITCH := 4.0

## Per-tier simultaneous voice caps. Tier 1-2 are protected from stealing but
## still capped; a request over its tier cap steals a lower-priority voice.
const TIER_CAPS := {
	TIER_CRITICAL_WARNING: 3,
	TIER_PLAYER_DAMAGE: 3,
	TIER_REWARD: 4,
	TIER_WEAPON_IDENTITY: 6,
	TIER_MODIFIER: 5,
	TIER_ROUTINE_IMPACT: 6,
	TIER_COSMETIC: 6,
}


class Voice:
	var id: int
	var hook: String
	var tier: int
	var key: String
	var order: int
	var started_at: float
	var ends_at: float
	var coalesced_count: int

	func _init(p_id: int, p_hook: String, p_tier: int, p_key: String, p_order: int,
			p_started_at: float, p_ends_at: float) -> void:
		id = p_id
		hook = p_hook
		tier = p_tier
		key = p_key
		order = p_order
		started_at = p_started_at
		ends_at = p_ends_at
		coalesced_count = 0


var max_voices: int = DEFAULT_MAX_VOICES
var coalesce_window_s: float = DEFAULT_COALESCE_WINDOW_S
var default_voice_s: float = DEFAULT_VOICE_S
var _tier_caps: Dictionary = TIER_CAPS.duplicate()
var _voices: Array[Voice] = []
## key -> {"time": float, "voice_id": int} for the last accepted request.
var _last_key: Dictionary = {}
var _next_id := 1
var _next_order := 0


## Admit a request. Returns:
##   play: true when the caller should start a new voice,
##   steal_voice_id: id of the voice to stop, or -1 when none is stolen,
##   coalesced_count: repeats folded into the live voice (0 for a new voice).
## `length_s` below zero uses default_voice_s. `key` empty disables coalescing.
func request(hook: String, tier: int, now_s: float, key: String,
		length_s: float = -1.0) -> Dictionary:
	var t := clampi(tier, MIN_TIER, MAX_TIER)
	var duration := default_voice_s if length_s < 0.0 else maxf(length_s, 0.0)
	prune(now_s)
	if key != "":
		var prev: Dictionary = _last_key.get(key, {})
		if not prev.is_empty():
			var prev_time := float(prev.get("time", 0.0))
			var prev_id := int(prev.get("voice_id", -1))
			var elapsed := now_s - prev_time
			if elapsed >= 0.0 and elapsed <= coalesce_window_s + TIME_EPSILON:
				var live := _voice_by_id(prev_id)
				if live != null:
					live.coalesced_count += 1
					return {
						"play": false,
						"steal_voice_id": -1,
						"coalesced_count": live.coalesced_count,
					}
	var stolen_id := -1
	if _voices.size() >= max_voices or _count_in_tier(t) >= tier_cap(t):
		var victim := _pick_victim(t)
		if victim == null:
			return {"play": false, "steal_voice_id": -1, "coalesced_count": 0}
		stolen_id = victim.id
		_voices.erase(victim)
	var voice := Voice.new(_next_id, hook, t, key, _next_order, now_s,
		now_s + duration)
	_next_id += 1
	_next_order += 1
	_voices.append(voice)
	if key != "":
		_last_key[key] = {"time": now_s, "voice_id": voice.id}
	return {"play": true, "steal_voice_id": stolen_id, "coalesced_count": 0}


## Drop voices that have finished by `now_s` and stale coalescing records.
func prune(now_s: float) -> void:
	var kept: Array[Voice] = []
	for voice in _voices:
		if voice.ends_at > now_s:
			kept.append(voice)
	_voices = kept
	var stale: Array[String] = []
	for key in _last_key:
		var rec: Dictionary = _last_key[key]
		var rec_time := float(rec.get("time", 0.0))
		var rec_id := int(rec.get("voice_id", -1))
		if now_s - rec_time > coalesce_window_s + TIME_EPSILON or _voice_by_id(rec_id) == null:
			stale.append(String(key))
	for key in stale:
		_last_key.erase(key)


func active_count(now_s: float) -> int:
	prune(now_s)
	return _voices.size()


func active_count_in_tier(tier: int, now_s: float) -> int:
	prune(now_s)
	return _count_in_tier(clampi(tier, MIN_TIER, MAX_TIER))


func coalesced_count_for(voice_id: int) -> int:
	var v := _voice_by_id(voice_id)
	return v.coalesced_count if v != null else 0


func tier_cap(tier: int) -> int:
	return int(_tier_caps.get(clampi(tier, MIN_TIER, MAX_TIER), max_voices))


func set_tier_cap(tier: int, cap: int) -> void:
	_tier_caps[clampi(tier, MIN_TIER, MAX_TIER)] = maxi(cap, 0)


## Cosmetic pitch variation that only consumes the RNG passed by the caller,
## never a gameplay RNG or a shared global one.
func varied_pitch(rng: RandomNumberGenerator, base_pitch: float = 1.0,
		spread: float = DEFAULT_PITCH_JITTER) -> float:
	var j := maxf(spread, 0.0)
	var scale := 1.0
	if j > 0.0:
		scale += rng.randf_range(-j, j)
	return clampf(base_pitch * scale, MIN_PITCH, MAX_PITCH)


func _count_in_tier(tier: int) -> int:
	var n := 0
	for voice in _voices:
		if voice.tier == tier:
			n += 1
	return n


func _voice_by_id(voice_id: int) -> Voice:
	for voice in _voices:
		if voice.id == voice_id:
			return voice
	return null


## Lowest-priority (highest tier number) unprotected voice that is no more
## important than the incoming tier; oldest first on ties.
func _pick_victim(incoming_tier: int) -> Voice:
	var best: Voice = null
	for voice in _voices:
		if voice.tier <= PROTECTED_MAX_TIER:
			continue
		if voice.tier < incoming_tier:
			continue
		if best == null:
			best = voice
		elif voice.tier > best.tier:
			best = voice
		elif voice.tier == best.tier and voice.order < best.order:
			best = voice
	return best
