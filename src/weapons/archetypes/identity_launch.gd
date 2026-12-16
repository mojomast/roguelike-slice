class_name IdentityLaunch
extends RefCounted
## Live cause metadata never crosses EffectEvent's JSON boundary. The existing
## owner-tick window also bounds retained snapshots for budget-deferred roots.

var slots: Array[Dictionary] = [{}, {}]
var ticks: Dictionary = {}
var _combos: Array[StringName] = [&"", &""]
var _pending: Array[bool] = [false, false]


func reset(slot: int) -> void:
	slots[slot] = {}
	_combos[slot] = &""
	_pending[slot] = false


func bind(slot: int, plan: Dictionary, look: Dictionary) -> void:
	var previous := slots[slot]
	if not previous.is_empty() and is_same(previous.plan, plan) and previous.look == look:
		return
	slots[slot] = {"slot": slot, "plan": plan, "look": look}
	slots[slot].make_read_only()


func select_combo(slot: int, combo: StringName) -> void:
	if combo != _combos[slot]:
		_combos[slot] = combo
		_pending[slot] = combo != &""


func announce(rack: WeaponRack, slot: int) -> void:
	if not _pending[slot] or slots[slot].is_empty():
		return
	_pending[slot] = false
	var build := rack.slots[slot]
	var plan: Dictionary = slots[slot].plan
	EventBus.weapon_audio_requested.emit({"phase": &"synergy", "archetype_id": build.archetype_id,
		"slot": slot, "revision": build.revision, "signature": plan.presentation_signature,
		"element_ids": plan.elements, "modifier_ids": [_combos[slot]]})


func at_tick(slot: int, tick: int) -> Dictionary:
	var launch: Dictionary = ticks.get(tick, {})
	return launch if launch.get("slot", -1) == slot else slots[slot]


static func attach(cause: Dictionary, launch: Dictionary) -> void:
	if launch.has("plan"):
		cause.plan = launch.plan
		cause.look = launch.look


static func lethal(space: ArchetypeSpace, event: EffectEvent, result: Dictionary,
		launch: Dictionary) -> void:
	if not result.get("killed", false) or not launch.has("plan") or event.generation != 0 \
			or event.payload.get("echo", false) or event.effect_id in [&"mirror_echo", &"echo_shot"]:
		return
	if space != null and space.has_method("note_root_kill"):
		space.call("note_root_kill", result, launch)
