class_name FusionPresenter
extends RefCounted
## Keeps the payload runner in step with the FusionCore and presents core
## changes: the absorb flash, recipe ignition, the ship aura, muzzle
## accents, and the EventBus announcements the HUD listens to.
## Infusions (elite Essence Orbs) get their own implosion flash.
## Owned by WeaponSystem; the VFX side is cosmetic and never feeds back.

var _rules: RuleSet = null
var _revision := -1
var _recipe_id: StringName = &""
var _aura_handle := 0
var _accent := 0
var _absorbed_seen := 0
var _infused_seen := 0


## Called every tick before the guns fire.
func update(core: FusionCore, payloads: FusionPayloads, world: WorldContext, main: WeaponDef,
		missile: WeaponDef, body: Node2D) -> void:
	core.observe(main.id if main else &"", missile.id if missile else &"", world.rules.i("fusion_slots"))
	if core.revision == _revision and world.rules == _rules:
		return
	_revision = core.revision
	_rules = world.rules
	payloads.configure(core.payload_essences(), core.potency_mult(),
		core.recursion() + world.rules.i("fusion_recursion"), core.proc_gap_mult())
	_present(core, world.player_pos, body)


func _present(core: FusionCore, at: Vector2, body: Node2D) -> void:
	if core.total_absorbed > _absorbed_seen:
		VFX.play(&"fusion_absorb", at)
	_absorbed_seen = core.total_absorbed
	if core.total_infused > _infused_seen and not core.infused.is_empty():
		var e := FusionLibrary.essence(core.infused[-1])
		VFX.play(&"essence_collect", at, {"color": e.color if e != null else Color.WHITE})
	_infused_seen = core.total_infused
	var recipe := core.recipe
	var id: StringName = recipe.id if recipe != null else &""
	if id != _recipe_id:
		stop()
		_recipe_id = id
		if recipe != null:
			if body != null and recipe.aura_vfx != &"":
				_aura_handle = VFX.attach(recipe.aura_vfx, body, {"color": recipe.color})
			if recipe.ignite_vfx != &"":
				VFX.play(recipe.ignite_vfx, at, {"color": recipe.color})
			EventBus.fusion_ignited.emit(id, at)
	var names := PackedStringArray()
	for wid in core.absorbed:
		var w := WeaponLibrary.get_weapon(wid)
		names.append(w.display_name if w != null else String(wid))
	EventBus.fusion_changed.emit(PackedStringArray(core.essences()), names, id)


## A muzzle accent per shot, cycling through the fused essences' colours.
func accent(core: FusionCore, at: Vector2) -> void:
	var ess := core.essences()
	if ess.size() < 2:
		return
	_accent += 1
	var e := FusionLibrary.essence(ess[1 + _accent % (ess.size() - 1)])
	if e != null and e.muzzle_vfx != &"":
		VFX.play(e.muzzle_vfx, at, {"color": e.color})


## Stops the ship aura (recipe lost, ship destroyed or scene exit).
func stop() -> void:
	if _aura_handle > 0:
		VFX.stop(_aura_handle)
	_aura_handle = 0
