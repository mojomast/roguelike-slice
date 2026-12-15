class_name SupportUnit
extends RefCounted
## Replace the previous frame's links with this snapshot. Breaking range,
## destroying the beacon or interrupting it removes the non-stacking bonus.

const DEF: FamilyTuning = preload("res://data/enemies_pending/support_unit.tres")
const MAX_LINKS := 4
var _id: int
var _interrupted_until := 0
var _alive := true


func _init(unit_id: int) -> void:
	_id = unit_id


func interrupt(tick: int) -> void:
	_interrupted_until = tick + int(DEF.behavior_params.interrupt_ticks)


func destroy() -> void:
	_alive = false


func links(tick: int, center: Vector2, allies: Array) -> Dictionary:
	var buffs := {}
	if not _alive or tick < _interrupted_until:
		return buffs
	for i in mini(allies.size(), 64):
		var ally: Dictionary = allies[i]
		if ally.id == _id or ally.get("hp", 1) <= 0 or ally.get("support", false):
			continue
		if center.distance_to(ally.pos) <= DEF.behavior_params.radius:
			buffs[ally.id] = DEF.behavior_params.damage_scale
		if buffs.size() >= MAX_LINKS:
			break
	return buffs
