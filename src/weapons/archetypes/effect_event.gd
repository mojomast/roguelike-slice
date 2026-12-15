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
