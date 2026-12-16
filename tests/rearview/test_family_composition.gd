extends GutTest
## Differential side/rail proof for one resolved plan and immutable launch-build
## stack ownership across a real rack swap between contrasting five-shot builds.

class Pilot:
	extends RefCounted
	var auto_fire := true
	func read(_ctx: WorldContext, _buy: bool) -> PlayerIntent:
		return PlayerIntent.new()


class Flight:
	extends CampaignFlight
	var damage: Dictionary = {}
	func _init() -> void:
		super(&"level_1", 7)
	func damage_target(mode: RearViewMode, id: int, amount: float) -> bool:
		if mode.rail_space.find_id(id) < 0:
			return false
		damage[id] = float(damage.get(id, 0.0)) + amount
		return true


var world: GameWorld
var mode: RearViewMode
var flight: Flight
var runtime: RailWeapons
var combat: CombatSpace
var side_world: WorldContext
var side_root: Node2D
var side_damage: Dictionary = {}
var old_scale := -1.0


func before_each() -> void:
	side_damage.clear()
	old_scale = LayerBalance.forced_scale
	LayerBalance.forced_scale = 1.0
	WeaveMods.clear_all()
	var rules := RuleSet.new()
	world = GameWorld.new()
	add_child_autofree(world)
	world.setup_run(preload("res://data/power_bar/classic.tres"), rules, 3, Pilot.new())
	world.ctx.rules = rules
	world.set_physics_process(false)
	mode = RearViewMode.new()
	add_child_autofree(mode)
	flight = Flight.new()
	mode.flight = flight
	mode.transition.phase = RearTransition.Phase.ACTIVE
	mode._health_current = 5.0
	mode._health_state = {"current": 5.0}
	runtime = RailWeapons.new()
	runtime.bind(world, mode)
	combat = CombatSpace.new()
	side_root = add_child_autofree(Node2D.new())
	side_world = WorldContext.new()
	side_world.combat = combat
	side_world.spawn_root = side_root
	side_world.bounds = Rect2(0, 0, 1280, 720)
	side_world.damage_handler = func(hb: Hitbox, amount: float, _at: Vector2) -> void:
		var entity := hb.entity()
		if entity != null:
			side_damage[entity.serial] = float(side_damage.get(entity.serial, 0.0)) + amount


func after_each() -> void:
	runtime.close()
	for enemy: Entity in side_world.enemies:
		enemy.free()
	side_world.enemies.clear()
	combat.dispose()
	WeaveMods.clear_all()
	LayerBalance.forced_scale = old_scale


func _bank(build: WeaponBuild, ids: Array, copies: Dictionary = {}) -> void:
	build.from_capsules.clear()
	for raw_id: Variant in ids:
		var id := StringName(raw_id)
		for _copy in int(copies.get(id, 1)):
			build.from_capsules.append(id)


func _one_accepted_copy_per_id(stack: LayerStack) -> Array[Dictionary]:
	var selected: Array[Dictionary] = []
	var seen: Dictionary = {}
	for pick: Dictionary in LegacyLayerBridge.picks(stack):
		var family := StringName(pick["family"])
		var id := StringName(pick["id"])
		if family == FamilyComposer.FAMILY_ELEMENT or family == FamilyComposer.FAMILY_TRIGGER:
			if seen.has(id):
				continue
			seen[id] = true
		selected.append(pick)
	return selected


func _side_enemy(at: Vector2, serial: int) -> void:
	var enemy := EnemyFactory.build(load("res://data/enemies/spinner.tres"), at)
	enemy.serial = serial
	side_root.add_child(enemy)
	for hb: Hitbox in enemy.get_components(Hitbox):
		hb.attach(combat)
	side_world.enemies.append(enemy)


func _rail_target(id: int, at: Vector3) -> void:
	mode.rail_space.spawn(id, at, Vector3.ZERO, 0.4)
	mode.entity_kinds[id] = &"drone"
	flight.sprites[id] = "drone_a"


func test_side_and_rail_consume_identical_resolved_plan_and_inflight_stacks() -> void:
	var system := WeaponSystem.new()
	add_child_autofree(system)
	var rack := WeaponRack.new()
	system.bind_rack(rack)
	_bank(rack.slots[0], [&"spread", &"burn", &"explode"],
		{&"burn": 2, &"explode": 2})
	_bank(rack.slots[1], [&"wave", &"burn", &"explode"])
	WeaveMods.load_bank(rack.slots[0])
	var presenter := system.weave_view
	world.controller.weapons.weave_view = presenter
	world.controller.weapons.rack = rack
	presenter.update(system, side_world)
	var old_stack := system.weave
	var old_plan := presenter.resolved_plan(old_stack)
	var new_stack_preview := LayerStack.new()
	new_stack_preview.from_dict({"v": 1, "layers": ["wave:1", "burn:1", "explode:1"]})
	assert_eq(old_plan["count"], 5)
	assert_eq(old_plan["delivery"], &"spread")
	assert_true(old_plan.is_read_only())
	_side_enemy(Vector2(200, 360), 1)
	_rail_target(1, Vector3(0, 0, 6))
	runtime.space.refresh()
	runtime.space.remember()
	var side_sim := system.weave_sim
	presenter.note_shot(system, runtime.main, Vector2(80, 360))
	assert_eq(side_sim.live_count, 5)
	var old_side := side_sim._pool[0]
	runtime.weave = old_stack
	runtime.weave_gap = 0.0
	runtime.layers.volley(runtime, runtime.main, Vector3(0, 0, 4))
	assert_eq(runtime.woven.live.size(), 5)
	var old_rail := runtime.woven.live[0]
	assert_eq(old_side.composition, old_rail.composition)
	assert_eq(old_side.composition, old_plan)
	assert_almost_eq(old_side.damage, float(old_rail.damage), 0.0001,
		"Logical damage matches before rail coordinate conversion")
	assert_eq(old_side.elements, old_rail.elements)
	assert_eq(old_side.triggers, old_rail.triggers)
	assert_almost_eq(side_sim.fx._copy_scale(&"burn", old_side.composition),
		runtime.layers.fx.copy_scale(old_rail.stack, &"burn"), 0.0001)

	var old_summary := WeaveVolley.summary(old_stack, old_plan)
	assert_true(rack.commit_swap(system.fusion, old_summary), "Exercise the real swap transaction")
	presenter.update(system, side_world)
	var new_stack := system.weave
	var new_plan := presenter.resolved_plan(new_stack)
	assert_eq(new_stack.to_dict(), new_stack_preview.to_dict())
	assert_eq(rack.slots[0].summary, old_summary)
	assert_string_contains(old_summary, "Active:")
	assert_eq(new_plan["count"], 5, "Both builds exercise the live count cap")
	assert_ne(old_plan["speed"], new_plan["speed"])
	assert_eq(new_plan["delivery"], &"wave")
	assert_eq(new_plan["movement"], &"wave")
	assert_true(new_plan.is_read_only())
	presenter._gap = 0.0 # The second build fires on the next allowed volley.
	presenter.note_shot(system, runtime.main, Vector2(80, 360))
	assert_eq(side_sim.live_count, 10)
	var new_side := side_sim._pool[LayerBalance.MAX_VOLLEY]
	runtime.weave = new_stack
	runtime.weave_gap = 0.0
	runtime.layers.volley(runtime, runtime.main, Vector3(0, 0, 4))
	assert_eq(runtime.woven.live.size(), 10)
	var new_rail := runtime.woven.live[LayerBalance.MAX_VOLLEY]
	assert_eq(new_side.composition, new_rail.composition)
	assert_eq(new_side.composition, new_plan)
	assert_almost_eq(new_side.damage, float(new_rail.damage), 0.0001)
	assert_eq(old_rail.stack, old_stack, "Old rail shot keeps its launch stack")
	assert_eq(new_rail.stack, new_stack)
	assert_eq(old_rail.composition["resolution_key"], old_plan["resolution_key"])
	assert_eq(old_side.composition["resolution_key"], old_plan["resolution_key"])
	assert_almost_eq(runtime.layers.fx.copy_scale(old_rail.stack, &"burn"), 1.35, 0.0001)
	assert_almost_eq(runtime.layers.fx.copy_scale(new_rail.stack, &"burn"), 1.0, 0.0001)
	assert_almost_eq(side_sim.fx._copy_scale(&"burn", old_side.composition), 1.35, 0.0001)
	assert_almost_eq(side_sim.fx._copy_scale(&"burn", new_side.composition), 1.0, 0.0001)

	rack.cooldown = 0.0
	var new_summary := WeaveVolley.summary(new_stack, new_plan)
	assert_true(rack.commit_swap(system.fusion, new_summary), "Return to legacy build A")
	presenter.update(system, side_world)
	var returned_plan := presenter.resolved_plan(system.weave)
	assert_eq(rack.active, 0)
	assert_same(returned_plan, old_plan,
		"A/B/A reuses the exact cached legacy plan object, not an equal rebuild")
	assert_same(presenter.resolved_plan(system.weave), old_plan,
		"Repeated legacy lookup also preserves object identity")

	for _tick in 40:
		side_sim.tick(GameWorld.DT, side_world, 1.0)
		runtime.space.refresh()
		runtime.layers.begin_tick(runtime, GameWorld.DT)
		RailWeaponMotion.step(runtime, GameWorld.DT)
		runtime.space.remember()
	assert_gt(float(side_damage.get(1, 0.0)), 0.0,
		"Old/new side volleys produce accepted contact damage after the swap")
	assert_gt(float(flight.damage.get(1, 0.0)), 0.0,
		"Old/new rail volleys produce accepted contact damage after the swap")
	assert_lte(side_sim.peak_live, LayerBalance.MAX_PROJECTILES)
	assert_lte(runtime.woven.capacity, LayerBalance.MAX_PROJECTILES)


func test_explicit_selected_copies_below_raw_inventory_drive_side_and_rail_damage() -> void:
	var raw := LayerStack.new()
	for id: StringName in [&"spread", &"burn", &"explode"]:
		var copies := 1 if id == &"spread" else 3
		for _copy in copies:
			raw.add_layer(id)
	var picks := _one_accepted_copy_per_id(raw)
	assert_false(picks.is_empty())
	var plan := WeaveVolley.resolve(raw, picks, 41)
	assert_eq(raw.stacks_of(&"burn"), 3)
	assert_eq(raw.stacks_of(&"explode"), 3)
	assert_eq(int(plan["stack_counts"][&"burn"]), 3)
	assert_eq(int(plan["element_copy_counts"][&"burn"]), 1)
	assert_eq(int(plan["trigger_copy_counts"][&"explode"]), 1)
	_side_enemy(Vector2(200, 360), 1)
	_rail_target(1, Vector3(0, 0, 6))
	runtime.space.refresh()
	runtime.space.remember()
	var side_sim := LayerSim.new()
	var explode := LayerLibrary.layer(&"explode")
	side_sim._budget = LayerBalance.MAX_PROCS_PER_TICK
	side_sim.fx.trigger(explode, Vector2(200, 360), 4.0, 0, side_world, plan)
	runtime.layers.budget = LayerBalance.MAX_PROCS_PER_TICK
	runtime.layers.fx.trigger(runtime, runtime.layers, explode, raw,
		Vector3(0, 0, 6), 4.0, 0, {}, plan)
	assert_almost_eq(float(side_damage.get(1, 0.0)), 4.0 * 0.7, 0.0001,
		"Side trigger uses one accepted copy, not three raw copies")
	assert_almost_eq(float(flight.damage.get(1, 0.0)), 4.0 * 0.7, 0.0001,
		"Rail trigger uses the same accepted copy count")
	side_damage.clear()
	flight.damage.clear()
	assert_eq(side_sim.on_shot(Vector2(80, 360), raw, 4.0, 1.0, plan), 5)
	var woven_weapon := runtime.main.duplicate() as WeaponDef
	woven_weapon.damage = 4.0
	runtime.weave = raw
	runtime.weave_gap = 0.0
	runtime.layers.volley(runtime, woven_weapon, Vector3(0, 0, 4), plan)
	assert_eq(runtime.woven.live.size(), 5)
	assert_almost_eq(side_sim.fx._copy_scale(&"burn", plan), 1.0, 0.0001)
	assert_almost_eq(runtime.layers.fx.copy_scale(raw, &"burn", plan), 1.0, 0.0001)
	assert_almost_eq(runtime.layers.fx.copy_scale(raw, &"burn"), 1.7, 0.0001,
		"Raw three-copy fallback remains inventory-only for this explicit plan")
	for _tick in 20:
		side_sim.tick(GameWorld.DT, side_world, 1.0)
		runtime.space.refresh()
		runtime.layers.begin_tick(runtime, GameWorld.DT)
		RailWeaponMotion.step(runtime, GameWorld.DT)
		runtime.space.remember()
	assert_gt(float(side_damage.get(1, 0.0)), 0.0)
	assert_gt(float(flight.damage.get(1, 0.0)), 0.0)
	var side_dot: Dictionary = side_sim._racks[1]["burn"]
	var rail_state: Dictionary = runtime.layers.fx.racks[1]
	var rail_dot: Dictionary = rail_state["dots"][&"burn"]
	assert_almost_eq(float(side_dot["dps"]), 4.0 * 0.8, 0.0001)
	assert_almost_eq(float(rail_dot["dps"]), 4.0 * 0.8, 0.0001,
		"Side and rail DOTs both execute one selected burn copy")
	assert_eq(raw.stacks_of(&"burn"), 3, "Execution never rewrites raw inventory")
