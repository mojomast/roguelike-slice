class_name WeaponRack
extends RefCounted
## Two weapon builds and the swap that exchanges which one is live.
## Slot A is index 0. Old snapshots have no rack: the caller loads their
## single upgrade list into A and leaves B empty.

const COUNT := 2
const SWAP_COOLDOWN := 0.45
## First woven volley after a swap. LayerSim multiplies element damage by this.
const ELEMENT_BOOST := 1.65
const SWAP_ANIM := 0.28

var slots: Array[WeaponBuild] = []
var active := 0
var cooldown := 0.0
var anim := 0.0
var bonus_volleys := 0
var charge_cancel: Callable = Callable()
## One run-scoped mechanic clock. It never resets on swap or perspective bind.
var mechanic_tick := 0
var mechanic_time := 0.0
var executor_state: Dictionary = {}
## Bound by WeaponSystem; invoked only when a save is captured, never per shot.
var executor_snapshot_handler: Callable = Callable()


func _init() -> void:
	var first := WeaponBuild.new()
	first.label = "A"
	var second := WeaponBuild.new()
	second.label = "B"
	slots = [first, second]


func current() -> WeaponBuild:
	return slots[active]


func tick(dt: float) -> void:
	cooldown = maxf(0.0, cooldown - dt)
	anim = maxf(0.0, anim - dt)


func can_swap() -> bool:
	return cooldown <= 0.0


func advance_mechanics(dt: float) -> void:
	mechanic_tick += 1
	mechanic_time += dt


func capture_executor() -> Dictionary:
	if executor_snapshot_handler.is_valid():
		var captured: Variant = executor_snapshot_handler.call()
		if captured is Dictionary:
			executor_state = (captured as Dictionary).duplicate(true)
	executor_state["tick"] = mechanic_tick
	executor_state["time"] = mechanic_time
	return executor_state.duplicate(true)


func restore_executor(data: Dictionary) -> void:
	executor_state = data.duplicate(true)
	mechanic_tick = maxi(0, int(data.get("tick", 0)))
	mechanic_time = maxf(0.0, float(data.get("time", 0.0)))
	var states: Variant = data.get("states", [])
	if states is Array:
		for index in mini(states.size(), slots.size()):
			var state: Variant = states[index]
			if state is Dictionary:
				slots[index].mechanic_state = (state as Dictionary).duplicate(true)


## Parks the live fusion and weave into the gun that is up, then loads the other.
## RunState upgrade arrays are rebound by rebind(). Returns false on cooldown.
func commit_swap(core: FusionCore, weave_summary: String) -> bool:
	if core == null or not can_swap():
		return false
	if charge_cancel.is_valid():
		charge_cancel.call()
	var leaving := current()
	if weave_summary != "":
		leaving.summary = weave_summary
	_copy_names(leaving.absorbed, core.absorbed)
	_copy_names(leaving.infused, core.infused)
	WeaveMods.capture_bank(leaving)
	active = 1 - active
	var entering := current()
	core.adopt(entering.absorbed, entering.infused)
	WeaveMods.load_bank(entering)
	if not entering.recipe.is_empty():
		var next: Array[StringName] = []
		next.assign(entering.recipe)
		WeaveMods.ladder = next
	cooldown = SWAP_COOLDOWN
	anim = SWAP_ANIM
	bonus_volleys = 1
	return true


static func rebind(run: RunState) -> void:
	if run == null or run.rack == null:
		return
	run.upgrades = run.rack.current().upgrades
	run.upgrade_ids = run.rack.current().upgrade_ids


func install(slot: int, def: UpgradeDef) -> bool:
	if slot < 0 or slot >= slots.size():
		return false
	return slots[slot].install(def)


func note_fusion(core: FusionCore) -> void:
	if core == null:
		return
	var build := current()
	_copy_names(build.absorbed, core.absorbed)
	_copy_names(build.infused, core.infused)


func line(index: int) -> String:
	var build := slots[index]
	var text := build.summary if build.summary != "" else "—"
	return "%s  %s" % [build.label, text]


func announce(flash: float) -> void:
	EventBus.weapon_rack_changed.emit(active, line(0), line(1), flash)


func to_snapshot() -> Array:
	var out: Array = []
	for build in slots:
		out.append(build.to_dict())
	return out


func from_snapshot(rows: Array, registry: UpgradeRegistry) -> void:
	for i in mini(rows.size(), slots.size()):
		var row: Variant = rows[i]
		if typeof(row) != TYPE_DICTIONARY:
			continue
		slots[i].from_dict(row, registry)
	if active < 0 or active >= slots.size():
		active = 0


static func _copy_names(into: Array[StringName], src: Array[StringName]) -> void:
	into.clear()
	for id in src:
		into.append(id)
