class_name WeaveMods
extends RefCounted
## Process-wide mod slots. One EventBus connection, so weapon tests that
## construct a WeaponSystem per case do not leak listeners. Run start clears
## the slots. Upgrade cards re-slot from upgrades_changed.

static var manual: Array[StringName] = []
static var from_upgrades: Array[StringName] = []
static var _listening := false


static func ensure_listening() -> void:
	if _listening:
		return
	_listening = true
	EventBus.upgrades_changed.connect(_on_upgrades)
	EventBus.run_started.connect(_on_run_started)


static func slot(id: StringName) -> void:
	if id == &"" or manual.has(id):
		return
	manual.append(id)


static func on_power_lost(keep: bool) -> void:
	if keep:
		return
	manual.clear()


static func clear_all() -> void:
	manual.clear()
	from_upgrades.clear()


static func _on_run_started(_seed: int) -> void:
	clear_all()


static func _on_upgrades(active: Array) -> void:
	from_upgrades.clear()
	for item: Variant in active:
		if item is UpgradeDef:
			var mod := LayerLibrary.mod_for_upgrade((item as UpgradeDef).id)
			if mod != null:
				from_upgrades.append(mod.id)
