class_name WeavePresenter
extends RefCounted
## Rebuilds the LayerStack from the Fusion Core, infused essences, slotted
## mods, capsule grants and drafted layers, and announces it. The woven
## volley runs at LayerBalance.live_scale(), which is on in a normal run.

static var _kill_bound := false
static var _active: WeaponSystem
static var _world: WorldContext

var stack := LayerStack.new()
var _signature := ""
var _demo: PackedStringArray = PackedStringArray()
var _locked := false
var _cli_read := false
var _revision := -1
var _mod_sig := ""
var _gap := 0.0
var _family_picks: Array[Dictionary] = []
var _family_revision := -1
var _family_selection_key := ""
var _plan: Dictionary = {}
var _plan_key := ""
var _system: WeaponSystem
var _family_build: WeaponBuild
var _family_serial := 0
var _announced_family_serial := -1


func update(system: WeaponSystem, world: WorldContext) -> void:
	refresh(system, world)
	_gap = maxf(0.0, _gap - world.dt)
	var scale := LayerBalance.live_scale()
	if scale <= 0.0:
		return
	system.weave_sim.tick(world.dt, world, scale)
	_drain_leech(system)


## Equip and editor transactions refresh immediately, even during hit-stop.
## This resolves the live stack without advancing any in-flight simulation.
func refresh(system: WeaponSystem, world: WorldContext) -> void:
	_system = system
	_sync_family_input()
	WeaveMods.ensure_listening()
	_bind_kills(system, world)
	_read_cli()
	var mod_sig := _mod_signature()
	if system.fusion.revision != _revision or mod_sig != _mod_sig:
		_revision = system.fusion.revision
		_mod_sig = mod_sig
		stack = _build(system.fusion)
		system.weave = stack
	var signature := stack.signature()
	if signature != _signature or _announced_family_serial != _family_serial:
		_signature = signature
		_announced_family_serial = _family_serial
		var named := stack.combo()
		var ids := PackedStringArray()
		for id in stack.ids():
			ids.append(String(id))
		var combo_id: StringName = named.id if named != null else &""
		WeaveMods.note_combo(combo_id)
		EventBus.weave_changed.emit(
			WeaveVolley.summary(stack, resolved_plan(stack)), ids, combo_id)


func note_shot(system: WeaponSystem, weapon: WeaponDef, origin: Vector2) -> void:
	_system = system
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
	var spawned := system.weave_sim.on_shot(
		origin, layers, damage, scale, resolved_plan(layers))
	system.weave_sim.element_boost = 1.0
	if spawned <= 0:
		return
	if boost > 1.0:
		system.swap_volleys -= 1
	_gap = LayerBalance.VOLLEY_GAP


func set_family_selection(picks: Array[Dictionary], revision: int) -> void:
	_family_build = null
	_family_picks = picks.duplicate(true)
	_family_revision = revision
	_family_selection_key = WeaveVolley.selection_key(_family_picks)
	_family_serial += 1
	_plan_key = ""


func resolved_plan(layers: LayerStack = null, revision: int = -1) -> Dictionary:
	_sync_family_input()
	var source := layers if layers != null else stack
	if source == null:
		return {}
	var effective_revision := _family_revision if revision < 0 else revision
	var key := "%d|%s|%s" % [
		effective_revision, source.signature(), _family_selection_key,
	]
	if key != _plan_key or _plan.is_empty():
		if _family_build != null and effective_revision == _family_build.revision:
			var cached := _family_build.cached_family_plan()
			if not cached.is_empty() and String(cached.get("resolution_key", "")) == key:
				_plan = cached
		if _plan.is_empty() or String(_plan.get("resolution_key", "")) != key:
			_plan = WeaveVolley.resolve(source, _family_picks, effective_revision)
			if _family_build != null and effective_revision == _family_build.revision:
				_family_build.cache_family_plan(_plan)
		_plan_key = key
	return _plan


func _sync_family_input() -> void:
	if _system == null or not is_instance_valid(_system) or _system.rack == null:
		return
	var build := _system.rack.current()
	if build == null:
		return
	if build == _family_build and build.revision == _family_revision \
			and build.modifier_picks == _family_picks:
		return
	_family_build = build
	_family_revision = build.revision
	_family_picks = build.modifier_picks.duplicate(true)
	_family_selection_key = WeaveVolley.selection_key(_family_picks)
	_family_serial += 1
	_plan = {}
	_plan_key = ""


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
	_family_build = null
	_family_picks.clear()
	_family_revision = -1
	_family_selection_key = ""
	_family_serial += 1
	_announced_family_serial = -1
	_plan = {}
	_plan_key = ""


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
