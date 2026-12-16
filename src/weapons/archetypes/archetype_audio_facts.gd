class_name ArchetypeAudioFacts
extends RefCounted
## Cosmetic facts only. Coalesce simultaneous contacts, never hold edges.

var _metadata: Array[Dictionary] = [{}, {}]
var _revisions: Array[int] = [-1, -1]
var _evolutions: Array[Array] = [[], []]
var _last: Array[Dictionary] = [{}, {}]


func reset_slot(slot: int) -> void:
	_revisions[slot] = -1
	_metadata[slot].clear()
	_evolutions[slot].clear()
	_last[slot].clear()


func set_metadata(slot: int, metadata: Dictionary) -> void:
	if slot < 0 or slot >= WeaponRack.COUNT:
		return
	var selected := {}
	for key in ["signature", "element_ids", "modifier_ids"]:
		if metadata.has(key):
			selected[key] = metadata[key]
	if _metadata[slot] != selected:
		_metadata[slot] = selected.duplicate(true)
		_revisions[slot] = -1


func begin_tick(rack: WeaponRack, slot: int) -> void:
	var build := rack.slots[slot]
	if _revisions[slot] == build.revision:
		return
	_revisions[slot] = build.revision
	cue(rack, slot, &"build")
	if _evolutions[slot] != build.evolution_ids:
		_evolutions[slot] = build.evolution_ids.duplicate()
		if not build.evolution_ids.is_empty():
			cue(rack, slot, &"evolution")


func cue(rack: WeaponRack, slot: int, phase: StringName, extra: Dictionary = {}) -> void:
	if rack == null or rack.slots[slot].archetype_id == &"":
		return
	if phase in [&"attack", &"impact", &"reflect"]:
		if _last[slot].get(phase, -1) == rack.mechanic_tick:
			return
		_last[slot][phase] = rack.mechanic_tick
	var fact := _metadata[slot].duplicate(true)
	fact.merge(extra)
	fact["archetype_id"] = rack.slots[slot].archetype_id
	fact["phase"] = phase
	fact["slot"] = slot
	fact["revision"] = rack.slots[slot].revision
	EventBus.weapon_audio_requested.emit(fact)
