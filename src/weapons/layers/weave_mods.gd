class_name WeaveMods
extends RefCounted
## Process-wide mod slots. One EventBus connection, so weapon tests that
## construct a WeaponSystem per case do not leak listeners. Run start clears
## the slots. Upgrade cards and power capsules slot layers into the weave.

static var manual: Array[StringName] = []
static var from_upgrades: Array[StringName] = []
## Layers a power capsule walked onto the ladder.
static var from_capsules: Array[StringName] = []
## One layer per drafted upgrade that has no LayerModDef of its own.
static var from_drafts: Array[StringName] = []
## Named combos this run has lit, in the order they first appeared.
static var seen_combos: Array[StringName] = []
static var _listening := false
static var _capsules := 0
## Empty means the fixed CAPSULE_LAYERS order. A variety run shuffles this.
static var ladder: Array[StringName] = []
## Mods slotted alongside the capsule ladder, one per layer step.
static var mod_queue: Array[StringName] = []
static var mod_cursor := 0
## Active build that should mirror the live banks. Null in tests and on the title.
static var mirror: WeaponBuild = null

## One layer per this many power capsules, so a normal run walks the ladder.
const CAPSULES_PER_LAYER := 5
## Order is the assembly: Sun Lance, then Plasma Fan, then Combustor, and on.
const CAPSULE_LAYERS: Array[StringName] = [
	&"pierce", &"burn", &"fork", &"shock", &"poison", &"helix",
	&"freeze", &"explode", &"mine", &"chain", &"boomerang", &"void",
]
## Every drafted upgrade with no dedicated mod still slots one of these.
const DRAFT_LAYERS: Array[StringName] = [
	&"burn", &"poison", &"shock", &"freeze", &"pierce", &"homing",
	&"split", &"chain", &"explode", &"fork", &"bleed", &"void",
]


static func ensure_listening() -> void:
	if _listening:
		return
	_listening = true
	EventBus.upgrades_changed.connect(_on_upgrades)
	EventBus.run_started.connect(_on_run_started)
	EventBus.pickup_collected.connect(_on_pickup)


static func slot(id: StringName) -> void:
	if id == &"" or manual.has(id):
		return
	manual.append(id)
	_mirror_out()


static func active_ladder() -> Array[StringName]:
	if ladder.is_empty():
		return CAPSULE_LAYERS
	return ladder


static func capture_bank(build: WeaponBuild) -> void:
	if build == null:
		return
	build.manual.clear()
	build.manual.assign(manual)
	build.from_capsules.clear()
	build.from_capsules.assign(from_capsules)
	build.seen_combos.clear()
	build.seen_combos.assign(seen_combos)
	build.capsules = _capsules


static func load_bank(build: WeaponBuild) -> void:
	if build == null:
		return
	manual.clear()
	manual.assign(build.manual)
	from_capsules.clear()
	from_capsules.assign(build.from_capsules)
	seen_combos.clear()
	seen_combos.assign(build.seen_combos)
	_capsules = build.capsules
	mirror = build


static func note_combo(id: StringName) -> void:
	if id == &"" or seen_combos.has(id):
		return
	seen_combos.append(id)
	_mirror_out()


static func on_power_lost(keep: bool) -> void:
	if keep:
		return
	manual.clear()
	_mirror_out()


static func clear_all() -> void:
	mirror = null
	manual.clear()
	from_upgrades.clear()
	from_capsules.clear()
	from_drafts.clear()
	seen_combos.clear()
	_capsules = 0
	ladder.clear()
	mod_queue.clear()
	mod_cursor = 0


static func _on_run_started(_seed: int) -> void:
	clear_all()


static func _on_pickup(pickup_id: StringName, _at: Vector2) -> void:
	if pickup_id != &"capsule":
		return
	_capsules += 1
	if _capsules % CAPSULES_PER_LAYER != 0:
		return
	var layers := active_ladder()
	var step := _capsules / CAPSULES_PER_LAYER - 1
	if step < 0 or layers.is_empty():
		return
	var id := layers[step % layers.size()]
	# A second pass over the same ladder stacks the copy. The default catalog
	# is unique, so one walk still grants each layer once.
	from_capsules.append(id)
	if not mod_queue.is_empty():
		slot(mod_queue[mod_cursor % mod_queue.size()])
		mod_cursor += 1
	_mirror_out()


static func _on_upgrades(active: Array) -> void:
	resolve_cards(active, ladder, from_upgrades, from_drafts)


## Cold builds supply local banks. Keep the same card order, ladder and caps as
## the live listener without swapping the global banks during a draft or load.
static func resolve_cards(active: Array, recipe: Array[StringName],
		mods: Array[StringName], drafts: Array[StringName]) -> void:
	mods.clear()
	drafts.clear()
	var pool := DRAFT_LAYERS if recipe.is_empty() else recipe
	for item: Variant in active:
		if not (item is UpgradeDef):
			continue
		var upgrade := item as UpgradeDef
		var mod := LayerLibrary.mod_for_upgrade(upgrade.id)
		if mod != null:
			mods.append(mod.id)
		else:
			var layer := pool[_index(upgrade.id, pool.size())]
			var cap := 1
			var def := LayerLibrary.layer(layer)
			if def != null:
				cap = maxi(1, def.stack_cap)
			if drafts.count(layer) < cap:
				drafts.append(layer)


## LayerStack evicts at the kind cap, so even identical inputs must be merged
## in exactly the same order for a parked build as for a live volley.
static func assemble(primary: StringName, absorbed: Array[StringName], infused: Array[StringName],
		secondary: StringName, mods: Array[StringName], slotted: Array[StringName],
		capsules: Array[StringName], drafts: Array[StringName]) -> LayerStack:
	var stack := LayerStack.new()
	stack.merge_weapon(primary)
	for id in absorbed:
		stack.merge_weapon(id)
	for id in infused:
		stack.merge_essence(id)
	stack.merge_weapon(secondary)
	for id in mods:
		stack.slot_mod(id)
	for id in slotted:
		stack.slot_mod(id)
	for id in capsules:
		stack.add_layer(id)
	for id in drafts:
		stack.add_layer(id)
	return stack


static func _mirror_out() -> void:
	if mirror == null:
		return
	capture_bank(mirror)


static func _index(id: StringName, n: int) -> int:
	var acc := 0
	var text := String(id)
	for i in text.length():
		acc = (acc * 33 + text.unicode_at(i)) % 1000003
	return acc % n
