class_name ArchetypeSpace
extends RefCounted
## Direct coordinate/damage/output boundary shared by horizontal and rail play.
## Implementations own no archetype behaviour and never invent gameplay facts.


func origin() -> Vector2:
	return Vector2.ZERO


func aim() -> Vector2:
	return Vector2.RIGHT


func source_id() -> int:
	return 0


func tick(_dt: float) -> void:
	pass


func targets() -> Array[Dictionary]:
	return []


func take_incoming() -> Array[Dictionary]:
	return []


func projectiles() -> Array[Dictionary]:
	return []


func take_graze_facts() -> Array[Dictionary]:
	return []


func context_facts() -> Dictionary:
	return {}


func reset_context() -> void:
	pass


func apply_region_damage(_event: EffectEvent, _shape: StringName) -> Array[Dictionary]:
	return []


func heal_player(_event: EffectEvent) -> Dictionary:
	return {"accepted": false, "restored": 0.0}


func apply_target_impulse(_id: int, _delta: Vector2) -> bool:
	return false


func nudge_projectile(_id: int, _delta: Vector2) -> bool:
	return false


func remove_projectile(_id: int, _reason: StringName) -> bool:
	return false


func capture_projectile(_id: int, _cause: Dictionary) -> bool:
	return false


func hold_projectile(_id: int, _at: Vector2) -> bool:
	return false


func release_projectile(_id: int, _at: Vector2, _velocity: Vector2,
		_damage: float, _cause: Dictionary) -> bool:
	return false


func spawn_output(_output: Dictionary, _event: EffectEvent, _cause_id: int) -> bool:
	return false


func sync_construct(_cause_id: int, _descriptor: Dictionary) -> bool:
	return false


func apply_damage(_event: EffectEvent) -> Dictionary:
	return {"accepted": false, "killed": false, "contact": false,
		"damage": 0.0, "overkill": 0.0, "target_id": 0}


func present(_event: EffectEvent) -> void:
	pass


func erase_output(_cause_id: int, _reason: StringName) -> void:
	pass


func close(_reason: StringName) -> void:
	pass
