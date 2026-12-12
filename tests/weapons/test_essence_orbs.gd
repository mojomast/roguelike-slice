extends GutTest
## Essence Orbs: elites drop an orb whose essence is infused straight into
## the Fusion Core. See docs/FUSION.md "Essence Orbs and elites".

const STAGE := preload("res://data/stages/stage_1.tres")
const LAYOUT := preload("res://data/power_bar/classic.tres")

var world: GameWorld


func after_each() -> void:
	if world != null:
		world.free()
		world = null


func _essences(ids: Array) -> Array[StringName]:
	var out: Array[StringName] = []
	for id in ids:
		out.append(StringName(id))
	return out


func _world() -> GameWorld:
	world = GameWorld.new()
	add_child(world)
	world.set_physics_process(false)
	var run := RunState.new(3)
	world.setup_run(LAYOUT, run.rules(), run.start_lives(), null)
	world.begin_sector(STAGE, run.rules(), run.sector_rng(), 0)
	return world


# --- Core ------------------------------------------------------------------------

func test_infuse_adds_an_essence_and_can_ignite_a_recipe() -> void:
	var core := FusionCore.new()
	core.observe(&"shot", &"", 2)
	assert_null(core.recipe, "a lone gun is not a fusion")
	var rev := core.revision
	core.infuse(&"split")
	assert_eq(core.infused, _essences(["split"]))
	assert_eq(core.essences(), _essences(["kinetic", "split"]))
	assert_gt(core.revision, rev, "infusing bumps the revision so the presenter reconfigures")
	assert_not_null(core.recipe)
	assert_eq(core.recipe.id, &"shotty_pew_pew", "Kinetic + infused Split ignites SHOTTY PEW PEW")
	assert_true(core.payload_essences().has(&"split"), "the infused essence fires as a payload")


func test_infused_essences_sit_between_absorbed_and_missile() -> void:
	var core := FusionCore.new()
	core.observe(&"shot", &"missile", 2)
	core.observe(&"laser", &"missile", 2)
	core.infuse(&"arc")
	assert_eq(core.essences(), _essences(["beam", "kinetic", "arc", "blast"]))


func test_infusions_are_capped_oldest_first() -> void:
	var core := FusionCore.new()
	core.observe(&"shot", &"", 2)
	core.infuse(&"arc")
	core.infuse(&"wave")
	core.infuse(&"pierce")
	assert_eq(FusionCore.MAX_INFUSED, 2)
	assert_eq(core.infused, _essences(["wave", "pierce"]), "the oldest infusion drops out")
	assert_eq(core.total_infused, 3)
	core.observe(&"double", &"", 2)
	assert_eq(core.infused.size(), 2, "absorbing a gun leaves infusions alone")


func test_most_specific_recipe_still_wins_with_infusions() -> void:
	var core := FusionCore.new()
	core.observe(&"rail", &"missile", 2)
	core.infuse(&"arc")
	assert_eq(core.recipe.id, &"omega_shotty", "Pierce + Blast + infused Arc ignites OMEGA SHOTTY")


func test_death_clears_infusions_unless_power_is_kept() -> void:
	var ws := WeaponSystem.new()
	add_child_autofree(ws)
	ws.fusion.observe(&"shot", &"", 2)
	ws.infuse(&"arc")
	assert_eq(ws.fusion.infused, _essences(["arc"]))
	var keep := RuleSet.new()
	var u := UpgradeDef.new()
	u.effects = {"keep_power_on_death": true}
	keep.apply(u)
	ws.on_power_lost(keep)
	assert_eq(ws.fusion.infused, _essences(["arc"]), "keep_power_on_death preserves the core")
	var rev := ws.fusion.revision
	ws.on_power_lost(RuleSet.new())
	assert_eq(ws.fusion.infused.size(), 0, "death empties infusions with the core")
	assert_gt(ws.fusion.revision, rev)


# --- Essence choice ---------------------------------------------------------------

func test_orb_essence_prefers_essences_the_core_lacks() -> void:
	var all: Array[StringName] = []
	for id: Variant in FusionLibrary.essence_ids():
		all.append(StringName(String(id)))
	var present := all.duplicate()
	present.erase(&"wave")
	var rng := SeededRng.new(5)
	for i in 20:
		assert_eq(FusionCore.choose_essence(rng, present), &"wave", "the only missing essence is picked")
	var some := _essences(["kinetic", "split", "blast"])
	for i in 50:
		var e := FusionCore.choose_essence(rng, some)
		assert_false(some.has(e), "never an essence already in the core")
		assert_true(all.has(e))
	for i in 10:
		assert_true(all.has(FusionCore.choose_essence(rng, all)), "a full core still gets an essence")


func test_orb_essence_is_deterministic_per_seed() -> void:
	var present := _essences(["kinetic"])
	var a := SeededRng.new(11)
	var b := SeededRng.new(11)
	var picks := {}
	for i in 30:
		var e := FusionCore.choose_essence(a, present)
		assert_eq(e, FusionCore.choose_essence(b, present), "same seed, same essence")
		picks[e] = true
	assert_gt(picks.size(), 1, "orbs vary within a run")


# --- Pickups ----------------------------------------------------------------------

func test_orb_pickup_ids_round_trip() -> void:
	assert_eq(PickupField.essence_of(PickupField.essence_pickup_id(&"arc")), &"arc")
	assert_eq(PickupField.essence_of(&"capsule"), &"")
	assert_eq(PickupField.essence_of(PickupField.BOMB_ID), &"")


func test_orbs_are_drawn_procedurally_and_drift_slower_than_capsules() -> void:
	var f: PickupField = add_child_autofree(PickupField.new())
	var w := WorldContext.new()
	w.player_alive = false
	var orb := f.spawn(PickupField.essence_pickup_id(&"arc"), Vector2(900, 120))
	var cap := f.spawn(&"capsule", Vector2(900, 360))
	assert_true(orb is EssenceOrb, "orbs are procedural, not skinned art")
	assert_eq((orb as EssenceOrb).glyph, FusionLibrary.essence(&"arc").glyph)
	for i in 60:
		f.tick(1.0 / 60.0, w)
	assert_gt(orb.position.x, cap.position.x, "orbs drift slower than capsules")
	assert_gt(orb.position.y, 120.0, "orbs ease toward the middle of the screen")


func test_orbs_reach_further_than_capsules() -> void:
	var f: PickupField = add_child_autofree(PickupField.new())
	var w := WorldContext.new()
	w.player_pos = Vector2(400, 360)
	var gap := PickupField.ORB_MAGNET - 10.0
	f.spawn(PickupField.essence_pickup_id(&"arc"), Vector2(400.0 - gap, 360))
	f.spawn(&"capsule", Vector2(400.0 + gap, 360))
	var got: Array[StringName] = []
	f.collected.connect(func(id: StringName, _at: Vector2) -> void: got.append(id))
	for i in 30:
		f.tick(1.0 / 60.0, w)
	assert_eq(got, [&"essence_arc"] as Array[StringName], "the orb is pulled in without a magnet; the capsule is not")


func test_collecting_an_orb_infuses_without_touching_the_power_bar() -> void:
	_world()
	var bar := world.controller.receiver.bar
	var cursor := bar.cursor
	var collected := bar.capsules_collected
	watch_signals(EventBus)
	world.pickups.spawn(PickupField.essence_pickup_id(&"arc"), PlayerController.SPAWN_POINT)
	world.step(GameWorld.DT)
	assert_eq(world.pickups.live.size(), 0, "the orb was collected")
	assert_eq(world.controller.weapons.fusion.infused, _essences(["arc"]))
	assert_signal_emitted(EventBus, "essence_infused")
	assert_signal_not_emitted(EventBus, "pickup_collected", "an orb is not a capsule")
	assert_eq(bar.cursor, cursor, "the power bar cursor does not move")
	assert_eq(bar.capsules_collected, collected)
	assert_eq(int(world.stats.capsules), 0)
	world.step(GameWorld.DT)
	assert_true(world.controller.weapons.fusion.essences().has(&"arc"))


# --- HUD --------------------------------------------------------------------------

func test_hud_tracks_infusions_and_discoveries() -> void:
	var hud: FusionHud = add_child_autofree(FusionHud.new())
	EventBus.essence_infused.emit(&"arc", Vector2.ZERO)
	EventBus.fusion_changed.emit(PackedStringArray(["kinetic", "arc"]), PackedStringArray(), &"")
	assert_eq(hud.infused, PackedStringArray(["arc"]))
	assert_string_contains(hud.get("_toast"), "ARC ESSENCE INFUSED")
	EventBus.fusion_changed.emit(PackedStringArray(["kinetic"]), PackedStringArray(), &"")
	assert_eq(hud.infused.size(), 0, "a cleared core drops the infused chips")
	EventBus.fusion_ignited.emit(&"thunderclap", Vector2.ZERO)
	assert_false(hud.discovered)
	EventBus.fusion_discovered.emit(&"thunderclap")
	assert_true(hud.discovered, "a first-ever ignition gets the discovery line")
	EventBus.fusion_ignited.emit(&"boomstick", Vector2.ZERO)
	assert_false(hud.discovered, "the next ignition starts plain")
