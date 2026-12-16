class_name AuditionPlan
extends RefCounted
## Pure, deterministic scheduler for the modular weapon audition harness.
##
## Given a weapon recipe id, modifier accent ids, a charge stage (0-4), a
## scenario and a seed it produces time-ordered twelve-layer events and runs
## them through a VoiceBudget to report active voices per 50 ms window plus
## coalesced and denied counts. tools/sfx/audition_export.py mirrors these
## constants and the event schedule so offline exports match the dev scene.

const LAYER_NAMES := [
	"attack", "body", "element", "accent",
	"charge_start", "charge_sustain", "charge_threshold",
	"release", "impact", "tail", "reflect", "overload",
]
const VARIATION_COUNT := 4
const WINDOW_S := 0.05
const MAX_CHARGE_STAGE := 4
const TIME_EPSILON := 1e-9

const SCENARIOS := ["single", "rapid_fire", "compare", "dense_combat"]

const SCENARIO_DURATION := {
	"single": 1.2,
	"rapid_fire": 2.0,
	"compare": 1.8,
	"dense_combat": 2.0,
}
const RAPID_FIRE_COUNT := 8
const RAPID_FIRE_PERIOD_S := 0.12
const COMPARE_SECOND_BLOCK_S := 0.8
const DENSE_SHOT_COUNT := 40
const DENSE_SHOT_PERIOD_S := 0.025

const CHARGE_STAGES := {
	0: [],
	1: ["charge_start"],
	2: ["charge_start", "charge_sustain"],
	3: ["charge_start", "charge_sustain", "charge_threshold"],
	4: ["charge_start", "charge_sustain", "charge_threshold", "release", "overload"],
}
const CHARGE_PRE_OFFSETS := {
	"charge_start": 0.0,
	"charge_sustain": 0.08,
	"charge_threshold": 0.18,
}
const CHARGE_RELEASE_OFFSET_S := 0.30
const OVERLOAD_OFFSET_S := 0.05

const WEAPON_SHOT_LAYERS := ["attack", "body", "element", "impact", "tail"]
const WEAPON_LAYER_OFFSETS := {
	"attack": 0.0,
	"body": 0.01,
	"element": 0.02,
	"impact": 0.06,
	"tail": 0.08,
}
const MODIFIER_LAYERS := {
	"split": ["accent"],
	"ricochet": ["accent"],
	"pierce": ["accent"],
	"chain": ["accent", "impact"],
	"homing": ["accent"],
	"returning": ["accent", "reflect"],
	"perfect_reflect": ["accent", "reflect"],
}
const MODIFIER_LAYER_OFFSETS := {
	"accent": 0.015,
	"impact": 0.065,
	"reflect": 0.10,
}
const MODIFIER_GAIN_SCALE := 0.65

const TIER_BY_LAYER := {
	"attack": VoiceBudget.TIER_WEAPON_IDENTITY,
	"body": VoiceBudget.TIER_WEAPON_IDENTITY,
	"element": VoiceBudget.TIER_WEAPON_IDENTITY,
	"accent": VoiceBudget.TIER_MODIFIER,
	"charge_start": VoiceBudget.TIER_WEAPON_IDENTITY,
	"charge_sustain": VoiceBudget.TIER_WEAPON_IDENTITY,
	"charge_threshold": VoiceBudget.TIER_WEAPON_IDENTITY,
	"release": VoiceBudget.TIER_WEAPON_IDENTITY,
	"impact": VoiceBudget.TIER_ROUTINE_IMPACT,
	"tail": VoiceBudget.TIER_COSMETIC,
	"reflect": VoiceBudget.TIER_MODIFIER,
	"overload": VoiceBudget.TIER_ROUTINE_IMPACT,
}
const LAYER_GAIN := {
	"attack": 0.80,
	"body": 0.85,
	"element": 0.65,
	"accent": 0.60,
	"charge_start": 0.70,
	"charge_sustain": 0.60,
	"charge_threshold": 0.75,
	"release": 0.80,
	"impact": 0.70,
	"tail": 0.60,
	"reflect": 0.70,
	"overload": 0.90,
}
const LAYER_LENGTH_S := {
	"attack": 0.12,
	"body": 0.30,
	"element": 0.32,
	"accent": 0.12,
	"charge_start": 0.30,
	"charge_sustain": 0.42,
	"charge_threshold": 0.16,
	"release": 0.28,
	"impact": 0.16,
	"tail": 0.40,
	"reflect": 0.24,
	"overload": 0.55,
}


static func hash_u32(text: String) -> int:
	var value := 2166136261
	for byte in text.to_utf8_buffer():
		value ^= int(byte)
		value = (value * 16777619) & 0xffffffff
	return value


static func variation_for(plan_seed: int, recipe: String, layer: String,
		shot_index: int) -> int:
	var key := "%d|%s|%s|%d" % [plan_seed, recipe, layer, shot_index]
	return hash_u32(key) % VARIATION_COUNT


static func build_events(weapon_id: String, modifier_ids: Array,
		charge_stage: int, scenario: String, plan_seed: int) -> Array[Dictionary]:
	var events: Array[Dictionary] = []
	if not SCENARIOS.has(scenario):
		return events
	match scenario:
		"single":
			_append_shot(events, weapon_id, modifier_ids, charge_stage, 0.0, true, plan_seed, 0)
		"rapid_fire":
			for i in RAPID_FIRE_COUNT:
				var t := float(i) * RAPID_FIRE_PERIOD_S
				_append_shot(events, weapon_id, modifier_ids, charge_stage, t, true, plan_seed, i)
		"compare":
			_append_shot(events, weapon_id, modifier_ids, charge_stage, 0.0, false, plan_seed, 0)
			_append_shot(events, weapon_id, modifier_ids, charge_stage,
				COMPARE_SECOND_BLOCK_S, true, plan_seed, 1)
		"dense_combat":
			for i in DENSE_SHOT_COUNT:
				var t := float(i) * DENSE_SHOT_PERIOD_S
				_append_shot(events, weapon_id, modifier_ids, charge_stage, t, true, plan_seed, i)
	events.sort_custom(_compare_events)
	return events


static func run(weapon_id: String, modifier_ids: Array, charge_stage: int,
		scenario: String, plan_seed: int) -> Dictionary:
	var events := build_events(weapon_id, modifier_ids, charge_stage, scenario, plan_seed)
	var duration := float(SCENARIO_DURATION.get(scenario, 1.2))
	var window_count := int(ceil(duration / WINDOW_S))
	var budget := VoiceBudget.new()
	var windows: Array[int] = []
	var coalesced := 0
	var denied := 0
	var played := 0
	var max_active := 0
	var index := 0
	for window in window_count:
		var sample_time := float(window + 1) * WINDOW_S
		while index < events.size() and float(events[index]["t"]) <= sample_time + TIME_EPSILON:
			var outcome := _request_event(budget, events[index])
			if bool(outcome["play"]):
				played += 1
			elif int(outcome["coalesced_count"]) > 0:
				coalesced += 1
			else:
				denied += 1
			index += 1
		var active := budget.active_count(sample_time)
		windows.append(active)
		if active > max_active:
			max_active = active
	while index < events.size():
		var outcome := _request_event(budget, events[index])
		if bool(outcome["play"]):
			played += 1
		elif int(outcome["coalesced_count"]) > 0:
			coalesced += 1
		else:
			denied += 1
		index += 1
	return {
		"events": events,
		"windows": windows,
		"voices_per_window": windows,
		"max_voices": max_active,
		"coalesced": coalesced,
		"denied": denied,
		"played": played,
		"duration": duration,
	}


static func _request_event(budget: VoiceBudget, event: Dictionary) -> Dictionary:
	var layer := String(event["layer"])
	var recipe := String(event["recipe"])
	var hook := "%s:%s" % [recipe, layer]
	var tier := int(event["tier"])
	var length_s := float(LAYER_LENGTH_S.get(layer, VoiceBudget.DEFAULT_VOICE_S))
	return budget.request(hook, tier, float(event["t"]), hook, length_s)


static func _append_shot(events: Array[Dictionary], weapon_id: String,
		modifier_ids: Array, charge_stage: int, trigger_t: float,
		use_modifiers: bool, plan_seed: int, shot_index: int) -> void:
	var stage := clampi(charge_stage, 0, MAX_CHARGE_STAGE)
	var release_t := trigger_t
	if stage > 0:
		var charge_layers: Array = CHARGE_STAGES.get(stage, [])
		for raw_layer in charge_layers:
			var layer := String(raw_layer)
			if layer == "release" or layer == "overload":
				continue
			var offset := float(CHARGE_PRE_OFFSETS.get(layer, 0.0))
			_append_layer(events, plan_seed, shot_index, weapon_id, layer,
				trigger_t + offset, 1.0)
		release_t = trigger_t + CHARGE_RELEASE_OFFSET_S
	for raw_layer in WEAPON_SHOT_LAYERS:
		var layer := String(raw_layer)
		var offset := float(WEAPON_LAYER_OFFSETS.get(layer, 0.0))
		_append_layer(events, plan_seed, shot_index, weapon_id, layer,
			release_t + offset, 1.0)
	if use_modifiers:
		var mod_index := 0
		for raw_mod in modifier_ids:
			var mod_id := String(raw_mod)
			if mod_id == "":
				continue
			var mod_layers: Array = MODIFIER_LAYERS.get(mod_id, ["accent"])
			for raw_layer in mod_layers:
				var layer := String(raw_layer)
				var offset := float(MODIFIER_LAYER_OFFSETS.get(layer, 0.015))
				offset += 0.005 * float(mod_index)
				_append_layer(events, plan_seed, shot_index, mod_id, layer,
					release_t + offset, MODIFIER_GAIN_SCALE)
			mod_index += 1
	if stage >= 4:
		_append_layer(events, plan_seed, shot_index, weapon_id, "release", release_t, 1.0)
		_append_layer(events, plan_seed, shot_index, weapon_id, "overload",
			release_t + OVERLOAD_OFFSET_S, 1.0)


static func _append_layer(events: Array[Dictionary], plan_seed: int,
		shot_index: int, recipe: String, layer: String, t: float, gain_scale: float) -> void:
	if not TIER_BY_LAYER.has(layer):
		return
	var variation := variation_for(plan_seed, recipe, layer, shot_index)
	var event := {
		"t": t,
		"recipe": recipe,
		"layer": layer,
		"variation": variation,
		"tier": int(TIER_BY_LAYER[layer]),
		"gain": float(LAYER_GAIN[layer]) * gain_scale,
	}
	events.append(event)


static func _compare_events(a: Dictionary, b: Dictionary) -> bool:
	var ta := float(a["t"])
	var tb := float(b["t"])
	if ta != tb:
		return ta < tb
	var ra := String(a["recipe"])
	var rb := String(b["recipe"])
	if ra != rb:
		return ra < rb
	var la := String(a["layer"])
	var lb := String(b["layer"])
	if la != lb:
		return la < lb
	var va := int(a["variation"])
	var vb := int(b["variation"])
	if va != vb:
		return va < vb
	return int(a["tier"]) < int(b["tier"])
