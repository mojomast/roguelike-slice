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


func on_cancel_charge(_reason: StringName, ctx: Dictionary) -> void:
	on_charge_stage(0, ctx)


## A request is provisional until the live space accepts it.
func on_operation_result(_request: Dictionary, _accepted: bool) -> void:
	pass


## Read-only geometry for bounded presentation records in the current space.
func constructs(_ctx: Dictionary) -> Array[Dictionary]:
	return []


## Parking suspends continuous output without resetting stored mechanic state.
## Unlike on_swap, this is the routine rack/perspective lifecycle operation.
func on_park(_reason: StringName) -> void:
	pass


## Reattach only durable state to a restored executor. Standalone behaviour
## snapshots also support debugging mid-frame; those output queues are NOT live.
func on_resume(_budget: EffectBudget) -> void:
	pass


## True swaps the archetype in; false swaps it out. This remains a hard reset.
func on_swap(_in_or_out: bool) -> void:
	pass


func snapshot() -> Dictionary:
	return {"v": SNAPSHOT_VERSION}


func restore(_data: Dictionary) -> void:
	pass
