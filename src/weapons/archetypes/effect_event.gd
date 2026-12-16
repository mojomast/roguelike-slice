class_name EffectEvent
extends RefCounted
## Deterministic effect identity plus explicit damage attribution.
## Tick and sequence default to -1 so EffectBudget can assign them on submission.

var source_id: int = 0
var archetype_id: StringName = &""
var effect_id: StringName = &""
var generation: int = 0
var tick: int = -1
var sequence: int = -1

var target_id: int = 0
var damage: float = 0.0
var damage_kind: StringName = &""
## Number of live secondary entities reserved while this effect is accepted.
var secondary_count: int = 0
var cosmetic_only: bool = false
## Earlier (archetype_id, effect_id) pairs, ordered from root to parent.
var ancestry: Array[Dictionary] = []
var payload: Dictionary = {}

var depth: int:
	get:
		return generation
	set(value):
		generation = value


## Creates an unsubmitted child. Repeating any ancestral pair is a cycle and
## EffectBudget refuses it; source attribution survives every generation.
func derive(child_effect_id: StringName, child_archetype_id: StringName = &"") -> EffectEvent:
	var child := EffectEvent.new()
	child.source_id = source_id
	child.archetype_id = archetype_id if child_archetype_id == &"" else child_archetype_id
	child.effect_id = child_effect_id
	child.generation = generation + 1
	child.target_id = target_id
	child.damage = damage
	child.damage_kind = damage_kind
	child.secondary_count = secondary_count
	child.cosmetic_only = cosmetic_only
	child.ancestry = ancestry.duplicate(true)
	child.ancestry.append({"archetype_id": archetype_id, "effect_id": effect_id})
	child.payload = payload.duplicate(true)
	return child


func identity() -> String:
	return "%d:%s:%s:%d:%d:%d" % [source_id, archetype_id, effect_id, generation, tick, sequence]


func attribution() -> Dictionary:
	return {
		"source_id": source_id,
		"archetype_id": archetype_id,
		"effect_id": effect_id,
		"generation": generation,
		"target_id": target_id,
		"damage": damage,
		"damage_kind": damage_kind,
	}


static func from_dict(data: Dictionary) -> EffectEvent:
	var event := EffectEvent.new()
	event.source_id = int(data.get("source_id", 0))
	event.archetype_id = StringName(String(data.get("archetype_id", "")))
	event.effect_id = StringName(String(data.get("effect_id", "")))
	event.generation = int(data.get("generation", 0))
	event.tick = int(data.get("tick", -1))
	event.sequence = int(data.get("sequence", -1))
	event.target_id = int(data.get("target_id", 0))
	event.damage = float(data.get("damage", 0.0))
	event.damage_kind = StringName(String(data.get("damage_kind", "")))
	event.secondary_count = int(data.get("secondary_count", 0))
	event.cosmetic_only = bool(data.get("cosmetic_only", false))
	var saved_ancestry: Variant = data.get("ancestry", [])
	if saved_ancestry is Array:
		for pair: Variant in saved_ancestry:
			if pair is Dictionary:
				event.ancestry.append((pair as Dictionary).duplicate(true))
	var saved_payload: Variant = data.get("payload", {})
	if saved_payload is Dictionary:
		event.payload = (saved_payload as Dictionary).duplicate(true)
	return event


func to_dict() -> Dictionary:
	return {
		"identity": identity(),
		"source_id": source_id,
		"archetype_id": archetype_id,
		"effect_id": effect_id,
		"generation": generation,
		"tick": tick,
		"sequence": sequence,
		"target_id": target_id,
		"damage": damage,
		"damage_kind": damage_kind,
		"secondary_count": secondary_count,
		"cosmetic_only": cosmetic_only,
		"ancestry": ancestry.duplicate(true),
		"payload": payload.duplicate(true),
	}
