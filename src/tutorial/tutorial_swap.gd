class_name TutorialSwap
extends RefCounted
## Swap lesson. With the dual loadout present (EventBus.weapon_rack_changed
## and RunState.rack), the real WeaponRack swaps: the sandbox run's parked
## slot gets a practice weapon card and the lesson waits for the rack to
## report the other slot live. Without it, a training-only practice swap
## toggles the sandbox rules' shot weapon. Either way only the throwaway
## training run changes.

const PRACTICE_CARD := &"wave_shot"
const PRACTICE_WEAPON := "wave"
const RACK_SIGNAL := &"weapon_rack_changed"

var uses_rack := false
var swapped := false
var _world: GameWorld
var _rack: Object
var _base_active := 0
var _base_rules: RuleSet
var _on_alt := false


static func rack_of(run: RunState) -> Object:
	if run == null or not EventBus.has_signal(RACK_SIGNAL):
		return null
	return run.get("rack") as Object


func arm(world: GameWorld, run: RunState, registry: UpgradeRegistry) -> void:
	disarm()
	_world = world
	swapped = false
	_on_alt = false
	_rack = rack_of(run)
	uses_rack = _rack != null
	if uses_rack:
		_base_active = int(_rack.get("active"))
		_dress_parked_slot(registry)
		EventBus.connect(RACK_SIGNAL, _on_rack_changed)
		_rack.call("announce", 0.0)
	elif world != null and world.ctx.rules != null:
		_base_rules = world.ctx.rules


func disarm() -> void:
	if EventBus.has_signal(RACK_SIGNAL) and EventBus.is_connected(RACK_SIGNAL, _on_rack_changed):
		EventBus.disconnect(RACK_SIGNAL, _on_rack_changed)
	if not uses_rack and _on_alt and _base_rules != null:
		_apply(_base_rules)
	_on_alt = false
	_rack = null


## Practice input. With the dual loadout, this is the same swap the Tab key
## sends, so the lesson changes the live gun. Without a rack it only retunes
## the throwaway training rules.
func press() -> bool:
	if uses_rack:
		if _world == null:
			return false
		EventBus.weapon_swap_requested.emit()
		return swapped
	if _world == null or _base_rules == null:
		return false
	_on_alt = not _on_alt
	if _on_alt:
		var alt := RuleSet.new()
		alt.values = _base_rules.values.duplicate()
		alt.values["shot_weapon"] = PRACTICE_WEAPON
		_apply(alt)
	else:
		_apply(_base_rules)
	swapped = true
	var at := _world.player.global_position if _world.player != null else Vector2.ZERO
	VFX.play(&"fusion_absorb", at)
	EventBus.sound_requested.emit("power_up", 1.35)
	EventBus.post_pulse_requested.emit(0.15, 0.35, 0.18)
	return true


## Display name of the gun that is live now.
func live_gun() -> String:
	if _world == null or _world.controller == null:
		return ""
	var weapon := _world.controller.weapons.main_weapon(_world.controller.receiver.bar)
	return weapon.display_name if weapon != null else ""


func _apply(rules: RuleSet) -> void:
	_world.ctx.rules = rules
	if _world.controller != null:
		_world.controller.apply_rules(rules)


func _dress_parked_slot(registry: UpgradeRegistry) -> void:
	if registry == null:
		return
	var card := registry.get_def(PRACTICE_CARD)
	if card == null:
		for def in registry.all():
			if String(def.effects.get("shot_weapon", "")) == PRACTICE_WEAPON:
				card = def
				break
	if card == null:
		return
	var parked := 1 - _base_active
	var slots: Array = _rack.get("slots")
	if parked < 0 or parked >= slots.size():
		return
	var build := slots[parked] as Object
	var owned: Array = build.get("upgrades") if build != null else []
	if owned.is_empty():
		_rack.call("install", parked, card)
		build.set("summary", card.display_name)


func _on_rack_changed(active: int, _slot_a: String, _slot_b: String, _flash: float) -> void:
	if active != _base_active:
		swapped = true
