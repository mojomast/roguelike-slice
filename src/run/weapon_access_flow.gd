class_name WeaponAccessFlow
extends Node
## Owns one acquisition modal and resumes its suspended continuation once.

var panel: WeaponOfferPanel
var catalog: WeaponOfferCatalog
var _registry: UpgradeRegistry
var _run: RunState
var _world: GameWorld
var _resume: Callable
var _opening := false
var _active := false
var _was_running := false


class OfferIntent extends HumanIntent:
	var gated: Dictionary = {}

	func gate(world: WorldContext) -> void:
		super.read(world, false)
		input_buffer.clear()
		_power_buffer = 0
		_fire_latched = false
		for action in ["move_left", "move_right", "move_up", "move_down", "fire",
				"power", "dash", "bomb", "parry", "lock_on", "charge", "focus",
				"overdrive", "weapon_swap"]:
			if Input.is_action_pressed(action):
				gated[action] = true

	func read(world: WorldContext, can_activate: bool) -> PlayerIntent:
		var intent := super.read(world, can_activate)
		for action: String in gated.keys():
			if not Input.is_action_pressed(action):
				gated.erase(action)
				continue
			if action.begins_with("move_"):
				intent.move = Vector2.ZERO
			else:
				intent.set("swap" if action == "weapon_swap" else action, false)
		return intent


func setup(host: Node, registry: UpgradeRegistry) -> void:
	_registry = registry
	catalog = WeaponOfferCatalog.load_live(registry)
	panel = WeaponOfferPanel.new()
	panel.name = "WeaponOfferPanel"
	var overlay := CanvasLayer.new()
	overlay.name = "WeaponOfferOverlay"
	overlay.layer = 40
	host.add_child(overlay)
	overlay.add_child(panel)
	panel.equip_requested.connect(_equip_selected)
	panel.keep_requested.connect(_finish)
	panel.slot_changed.connect(_slot_changed)


func active() -> bool:
	return _active


func begin(run: RunState, world: GameWorld, opening: bool, autoplay: bool,
		resume: Callable) -> bool:
	if _active or run == null or world == null:
		return false
	if opening and run.weapon_opening_done:
		return false
	if not opening and run.weapon_offer_sector >= run.sector:
		return false
	_run = run
	_world = world
	_opening = opening
	_resume = resume
	_active = true
	_was_running = world.running
	world.running = false
	world.feel.kit.cancel_charge(&"weapon_offer")
	world.controller.weapons.cancel_charge(&"weapon_offer")
	_show(run.rack.active)
	if autoplay:
		if panel.current_offer().is_empty():
			panel.request_keep()
		else:
			panel.equip_selected()
	return true


func equip(id: StringName, slot: int) -> bool:
	if _run == null or slot < 0 or slot >= WeaponRack.COUNT:
		return false
	var entry := catalog.get_entry(id)
	if not _run.rack.slots[slot].equip(entry):
		return false
	if slot == _run.rack.active:
		var weapons := _world.controller.weapons
		weapons.cancel_charge(&"equip")
		weapons.stop_beams()
		var bar := _world.controller.receiver.bar
		var secondary := weapons.missile_weapon(bar)
		weapons.fusion.observe(weapons.main_weapon(bar).id,
			secondary.id if secondary != null else &"", bar.rules.i("fusion_slots"))
		weapons.weave_view.refresh(weapons, _world.ctx)
	_run.rack.announce(0.0)
	return true


func cancel() -> void:
	_active = false
	_resume = Callable()
	if panel != null:
		panel._finish()
	_run = null
	_world = null


func _context(slot: int) -> Dictionary:
	var build := _run.rack.slots[slot]
	var other := _run.rack.slots[1 - slot]
	var banished: Array[StringName] = []
	for entry in catalog.entries():
		if _registry.is_banished(entry.source_card_id) or _registry.is_banished(entry.weapon_id):
			banished.append(entry.weapon_id)
	return {"slot": slot,
		"banished": banished,
		"owned": [build.primary_id, build.secondary_id],
		"other_owned": [other.primary_id, other.secondary_id]}


func _show(slot: int) -> void:
	if _opening:
		panel.open_opening(WeaponAcquisition.opening_offer(catalog, _run.run_seed,
			_context(slot)), slot)
	else:
		panel.open_recurring(WeaponAcquisition.recurring_offer(catalog, _run.run_seed,
			_run.sector, _context(slot)), slot)


func _slot_changed(slot: int) -> void:
	if _active and not _opening:
		_show(slot)


func _equip_selected(id: StringName, slot: int) -> void:
	if not _active:
		return
	var offered := false
	for entry in panel.current_offer():
		if entry.weapon_id == id:
			offered = true
	if offered and equip(id, slot):
		_finish()


func _finish() -> void:
	if not _active:
		return
	_active = false
	if _opening:
		_run.weapon_opening_done = true
	else:
		_run.weapon_offer_sector = _run.sector
	var pilot := _world.controller.intent_source as HumanIntent
	if pilot != null:
		var gate := OfferIntent.new()
		gate.auto_fire = pilot.auto_fire
		gate.follow_settings = pilot.follow_settings
		gate.gate(_world.ctx)
		_world.set_intent_source(gate)
	_world.running = _was_running
	var continuation := _resume
	_resume = Callable()
	if continuation.is_valid():
		continuation.call()
