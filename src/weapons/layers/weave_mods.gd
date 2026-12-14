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


static func note_combo(id: StringName) -> void:
	if id == &"" or seen_combos.has(id):
		return
	seen_combos.append(id)


static func on_power_lost(keep: bool) -> void:
	if keep:
		return
	manual.clear()


static func clear_all() -> void:
	manual.clear()
	from_upgrades.clear()
	from_capsules.clear()
	from_drafts.clear()
	seen_combos.clear()
	_capsules = 0


static func _on_run_started(_seed: int) -> void:
	clear_all()


static func _on_pickup(pickup_id: StringName, _at: Vector2) -> void:
	if pickup_id != &"capsule":
		return
	_capsules += 1
	if _capsules % CAPSULES_PER_LAYER != 0:
		return
	var step := _capsules / CAPSULES_PER_LAYER - 1
	if step < 0:
		return
	var id := CAPSULE_LAYERS[step % CAPSULE_LAYERS.size()]
	if not from_capsules.has(id):
		from_capsules.append(id)


static func _on_upgrades(active: Array) -> void:
	from_upgrades.clear()
	from_drafts.clear()
	for item: Variant in active:
		if not (item is UpgradeDef):
			continue
		var upgrade := item as UpgradeDef
		var mod := LayerLibrary.mod_for_upgrade(upgrade.id)
		if mod != null:
			from_upgrades.append(mod.id)
		else:
			var layer := DRAFT_LAYERS[_index(upgrade.id, DRAFT_LAYERS.size())]
			if not from_drafts.has(layer):
				from_drafts.append(layer)


static func _index(id: StringName, n: int) -> int:
	var acc := 0
	var text := String(id)
	for i in text.length():
		acc = (acc * 33 + text.unicode_at(i)) % 1000003
	return acc % n
