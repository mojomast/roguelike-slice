class_name ArchetypeBehaviour
extends RefCounted
## Stateless callback surface implemented by each runtime archetype.
## Subclasses own their state and serialize only deterministic, JSON-safe data.

const SNAPSHOT_VERSION := 1


func on_fire(_ctx: Dictionary) -> void:
	pass


func on_tick(_dt: float, _ctx: Dictionary) -> void:
	pass


func on_hit(_event: EffectEvent) -> void:
	pass


func on_kill(_event: EffectEvent) -> void:
	pass


func on_reflect(_event: EffectEvent) -> void:
	pass


func on_charge_stage(_stage: int, _ctx: Dictionary) -> void:
	pass


## True swaps the archetype in; false swaps it out.
func on_swap(_in_or_out: bool) -> void:
	pass


func snapshot() -> Dictionary:
	return {"v": SNAPSHOT_VERSION}


func restore(_data: Dictionary) -> void:
	pass
