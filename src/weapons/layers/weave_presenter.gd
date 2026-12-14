class_name WeavePresenter
extends RefCounted
## Rebuilds the LayerStack from the Fusion Core, infused essences, slotted
## mods, capsule grants and drafted layers, and announces it. The woven
## volley runs at LayerBalance.live_scale(), which is on in a normal run.

var stack := LayerStack.new()
var _signature := ""
var _demo: PackedStringArray = PackedStringArray()
var _locked := false
var _cli_read := false
var _revision := -1
var _mod_sig := ""
var _gap := 0.0

static var _kill_bound := false
static var _active: WeaponSystem
static var _world: WorldContext


func update(system: WeaponSystem, world: WorldContext) -> void:
	WeaveMods.ensure_listening()
	_bind_kills(system, world)
	_read_cli()
	var mod_sig := _mod_signature()
	if system.fusion.revision != _revision or mod_sig != _mod_sig:
		_revision = system.fusion.revision
		_mod_sig = mod_sig
		var built := _build(system.fusion)
		stack = built
		system.weave = built
		var signature := built.signature()
		if signature != _signature:
			_signature = signature
			var named := built.combo()
			var ids := PackedStringArray()
			for id in built.ids():
				ids.append(String(id))
			var combo_id: StringName = named.id if named != null else &""
			WeaveMods.note_combo(combo_id)
			EventBus.weave_changed.emit(built.compact(), ids, combo_id)
	_gap = maxf(0.0, _gap - world.dt)
	var scale := LayerBalance.live_scale()
	if scale <= 0.0:
		return
	system.weave_sim.tick(world.dt, world, scale)
	_drain_leech(system)


func note_shot(system: WeaponSystem, weapon: WeaponDef, origin: Vector2) -> void:
	var scale := LayerBalance.live_scale()
	if scale <= 0.0 or weapon == null or _gap > 0.0:
		return
	var layers := system.weave if system.weave != null else stack
	if layers == null or layers.is_empty():
		return
	var damage := weapon.damage
	if _world != null and _world.rules != null:
		damage *= _world.rules.f("damage_mult")
	var boost := 1.0
	if system.swap_volleys > 0:
		boost = WeaponRack.ELEMENT_BOOST
	system.weave_sim.element_boost = boost
	var spawned := system.weave_sim.on_shot(origin, layers, damage, scale)
	system.weave_sim.element_boost = 1.0
	if spawned <= 0:
		return
	if boost > 1.0:
		system.swap_volleys -= 1
	_gap = LayerBalance.VOLLEY_GAP


func note_kill(system: WeaponSystem, at: Vector2, world: WorldContext) -> void:
	var scale := LayerBalance.live_scale()
	if scale <= 0.0:
		return
	system.weave_sim.note_kill(at, world, scale)


func on_power_lost(keep: bool) -> void:
	WeaveMods.on_power_lost(keep)
	_signature = ""
	_revision = -1
	_mod_sig = ""
	_gap = 0.0


func _mod_signature() -> String:
	var parts := PackedStringArray()
	for id in WeaveMods.from_upgrades:
		parts.append(String(id))
	parts.append("|")
	for id in WeaveMods.manual:
		parts.append(String(id))
	parts.append("|")
	for id in WeaveMods.from_capsules:
		parts.append(String(id))
	parts.append("|")
	for id in WeaveMods.from_drafts:
		parts.append(String(id))
	return "+".join(parts)


func _build(core: FusionCore) -> LayerStack:
	var built := LayerStack.new()
	if _locked:
		for id in _demo:
			built.add_layer(StringName(id))
		return built
	if core == null:
		return built
	built.merge_weapon(core.primary)
	for weapon_id in core.absorbed:
		built.merge_weapon(weapon_id)
	for essence_id in core.infused:
		built.merge_essence(essence_id)
	built.merge_weapon(core.missile)
	for mod_id in WeaveMods.from_upgrades:
		built.slot_mod(mod_id)
	for mod_id in WeaveMods.manual:
		built.slot_mod(mod_id)
	for layer_id in WeaveMods.from_capsules:
		built.add_layer(layer_id)
	for layer_id in WeaveMods.from_drafts:
		built.add_layer(layer_id)
	return built


func _bind_kills(system: WeaponSystem, world: WorldContext) -> void:
	_active = system
	_world = world
	if _kill_bound:
		return
	_kill_bound = true
	EventBus.enemy_destroyed.connect(_on_enemy_destroyed)


static func _on_enemy_destroyed(_id: StringName, at: Vector2, _points: int) -> void:
	if _active == null or not is_instance_valid(_active) or _world == null:
		return
	_active.weave_view.note_kill(_active, at, _world)


func _read_cli() -> void:
	if _cli_read:
		return
	_cli_read = true
	var spec := String(CliArgs.from_os().get("weave", ""))
	if spec == "":
		return
	_locked = true
	if spec == "demo":
		_demo = PackedStringArray(["orbit", "homing", "split", "burn", "poison", "shock", "explode"])
		return
	var named := LayerLibrary.combo(StringName(spec))
	if named != null:
		_demo = named.requires
		return
	for piece in spec.split(","):
		var id := piece.strip_edges()
		if id != "":
			_demo.append(id)


func _drain_leech(system: WeaponSystem) -> void:
	var gained := system.weave_sim.leech
	if gained <= 0.0:
		return
	system.weave_sim.leech = 0.0
	var body := system.get_parent() as Entity
	if body == null:
		return
	var health := body.health()
	if health != null:
		health.heal(gained)
