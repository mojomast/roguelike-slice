class_name WeaponAudioRuntime
extends RefCounted
## Event edge and ownership state only. The director alone admits players.

const STAGES := {"charge_start": 1, "charge_sustain": 2, "charge_threshold": 3}
const MAX_IDS := 12

var bank := WeaponAudioBank.new()
var build: Dictionary = {}
var installed: Array[Dictionary] = [{}, {}]
var revisions := [-1, -1]
var stage := 0
var threshold := 0
var paused := false
var modal := false
var typing := false
var finale_time := -1.0


func retire(reason: StringName) -> void:
	stage = 0
	threshold = 0
	if reason in [&"swap", &"close", &"run_start", &"run_end", &"replace"]:
		build = {}
	if reason in [&"close", &"run_start", &"run_end"]:
		installed = [{}, {}]
		revisions.fill(-1)
		paused = false
		modal = false
		typing = false
		finale_time = -1.0


func receive(audio: AudioDirector, cue: Dictionary) -> void:
	var family := String(WeaponAudioProfile.canonical_archetype(cue.get("archetype_id", &"")))
	var phase := String(cue.get("phase", ""))
	if family == "":
		return
	if phase == "build":
		_install(audio, family, cue)
		return
	var current := _matches(family, cue)
	if phase in ["cancel", "close"]:
		if current or build.is_empty():
			var reason := StringName(cue.get("reason", phase))
			if current and reason == &"replace":
				revisions[build.slot] = -1
				installed[build.slot] = {}
			audio.retire_archetype_audio(reason)
		return
	if paused or modal or typing or audio.get_tree().paused:
		return
	if STAGES.has(phase):
		var next := int(STAGES[phase])
		# A late sustain/threshold after cancel cannot resurrect a lease.
		if not current or (stage == 0 and next != 1):
			return
		if phase == "charge_threshold":
			var edge := clampi(int(cue.get("stage", 1)), 1, 3)
			if edge <= threshold:
				return
			threshold = edge
		elif next <= stage:
			return
		stage = next
		audio.play_weapon_layer(family, phase)
		return
	var perfect := bool(cue.get("perfect", false))
	match phase:
		"attack", "impact":
			var selected := build if current else {}
			if cue.has("element_ids") or cue.has("modifier_ids"):
				selected = _selection(cue)
			_mix(audio, family, phase, selected)
		"reflect":
			audio.play_weapon_layer(family, phase, WeaponAudioProfile.PERFECT_CAPTURE_PITCH if perfect else 1.0)
		"release", "overload":
			if not current and not build.is_empty():
				return
			stage = 0
			threshold = 0
			audio.stop_weapon_loop()
			var overloaded := phase == "overload" or perfect or int(cue.get("stage", 0)) >= 3
			if phase == "release" and not (overloaded and family == "solar_lance"):
				audio.play_weapon_layer(family, "release")
			if overloaded:
				audio.play_weapon_layer(family, "overload")
		"evolution", "synergy":
			var ids: Variant = cue.get("modifier_ids", [])
			var id := "" if ids.is_empty() else String(ids[0])
			var named: Dictionary = WeaponAudioProfile.MANIFEST.data[phase + "_cues"].get(id, {})
			audio.play_weapon_layer(named.get("recipe", family), phase, 1.0, int(named.get("variation", 0)))
		"overdrive":
			finale(audio, family, 1.0)


func finale(audio: AudioDirector, family: String, pitch: float) -> void:
	if audio._duck_now - finale_time <= VoiceBudget.DEFAULT_COALESCE_WINDOW_S:
		return
	if audio.play_weapon_layer(family, "release", pitch, 1, VoiceBudget.TIER_REWARD):
		finale_time = audio._duck_now


func _matches(family: String, cue: Dictionary) -> bool:
	return not build.is_empty() and family == build.family \
		and int(cue.get("slot", build.slot)) == build.slot \
		and int(cue.get("revision", build.revision)) == build.revision \
		and _signature(cue.get("signature", build.signature)) == build.signature


func _signature(value: String) -> String:
	return value.strip_edges().left(WeaponAudioProfile.MAX_SIGNATURE_CHARS)


func _install(audio: AudioDirector, family: String, cue: Dictionary) -> void:
	var slot := int(cue.get("slot", maxi(audio._rack_active_slot, 0)))
	if slot < 0 or slot > 1:
		return
	var revision := int(cue.get("revision", maxi(revisions[slot], 0)))
	if revision < revisions[slot] or revision < 0:
		return
	var next := _selection(cue)
	next.family = family
	next.slot = slot
	next.revision = revision
	next.signature = _signature(cue.get("signature", ""))
	if next == build:
		return
	if not build.is_empty():
		audio.retire_archetype_audio(&"replace")
	build = next
	installed[slot] = build
	revisions[slot] = revision
	audio.resolve_weapon_profile(StringName(family), build.signature, revision)


func _selection(cue: Dictionary) -> Dictionary:
	var element := ""
	var accents: Array[String] = []
	for field: String in ["element_ids", "modifier_ids"]:
		var ids: Variant = cue.get(field, [])
		for index in mini(ids.size(), MAX_IDS):
			var recipe := bank.accent_for(String(ids[index]))
			if recipe == "":
				continue
			if field == "element_ids" and recipe.begins_with("element_") and element == "":
				element = recipe
			elif recipe != element and not accents.has(recipe) and accents.size() < 2:
				accents.append(recipe)
	return {"element": element, "accents": accents}


func _mix(audio: AudioDirector, family: String, phase: String, selected: Dictionary) -> void:
	var element := String(selected.get("element", ""))
	var accents: Array = selected.get("accents", [])
	audio.play_weapon_layer(family, phase)
	if phase == "impact":
		if element != "" or not accents.is_empty():
			audio.play_weapon_layer(element if element != "" else accents[0], "accent")
		return
	audio.play_weapon_layer(family, "body")
	audio.play_weapon_layer(family if element == "" else element, "element")
	for accent: String in accents:
		audio.play_weapon_layer(accent, "accent")
	audio.play_weapon_layer(family, "tail")
