extends GutTest
## Live selected-family volleys preserve authored numbers, raw v1 inventory and
## launch-time element/trigger ownership while executing real side-view shots.

var combat: CombatSpace
var world: WorldContext
var root: Node2D
var damage: Dictionary = {}
var _booted := false


func before_each() -> void:
	_boot()


func after_each() -> void:
	LayerBalance.forced_scale = -1.0
	if not _booted:
		return
	for enemy: Entity in world.enemies:
		enemy.free()
	world.enemies.clear()
	combat.dispose()
	_booted = false


func _boot() -> void:
	combat = CombatSpace.new()
	root = add_child_autofree(Node2D.new())
	world = WorldContext.new()
	world.combat = combat
	world.spawn_root = root
	world.bounds = Rect2(0, 0, 1280, 720)
	damage.clear()
	world.damage_handler = func(hb: Hitbox, amount: float, _at: Vector2) -> void:
		var entity := hb.entity()
		if entity != null:
			damage[entity.serial] = float(damage.get(entity.serial, 0.0)) + amount
	_booted = true


func _enemy(at: Vector2, serial: int) -> Entity:
	var enemy := EnemyFactory.build(load("res://data/enemies/spinner.tres"), at)
	enemy.serial = serial
	root.add_child(enemy)
	for hb: Hitbox in enemy.get_components(Hitbox):
		hb.attach(combat)
	world.enemies.append(enemy)
	return enemy


func _stack(ids: Array, copies: Dictionary = {}) -> LayerStack:
	var stack := LayerStack.new()
	for raw_id: Variant in ids:
		var id := StringName(raw_id)
		for _copy in int(copies.get(id, 1)):
			stack.add_layer(id)
	return stack


func test_selected_family_plan_preserves_authored_copy_scaling_and_beats_max_merge() -> void:
	var stack := _stack(
		[&"spread", &"wave", &"fork", &"burn", &"poison", &"shock",
			&"explode", &"lightning"],
		{&"spread": 3, &"burn": 2, &"shock": 2, &"explode": 2, &"lightning": 3})
	var presenter := WeavePresenter.new()
	var plan := presenter.resolved_plan(stack, 17)
	assert_eq(plan["delivery"], &"spread")
	assert_eq(plan["movement"], &"wave")
	assert_eq(plan["count"], LayerBalance.MAX_VOLLEY)
	assert_almost_eq(float(plan["speed"]), 620.0, 0.0001)
	assert_almost_eq(float(plan["life"]), 0.9, 0.0001)
	assert_almost_eq(float(plan["radius"]), 12.0, 0.0001)
	assert_almost_eq(float(plan["spread"]), 44.64, 0.0001)
	assert_eq(int(plan["motion"]), LayerDef.MOTION_RADIAL)
	assert_eq(int(plan["split"]), 0)
	assert_eq(int(plan["chain"]), 0)
	assert_eq(int(plan["revision"]), 17)
	assert_true(plan.is_read_only())
	var element_params: Dictionary = plan["element_params_by_id"]
	var trigger_params: Dictionary = plan["trigger_params_by_id"]
	var burn: Dictionary = element_params[&"burn"]
	var poison: Dictionary = element_params[&"poison"]
	var shock: Dictionary = element_params[&"shock"]
	assert_almost_eq(float(burn["damage_scale"]), 1.6, 0.0001)
	assert_almost_eq(float(burn["duration"]), 2.4, 0.0001)
	assert_almost_eq(float(poison["damage_scale"]), 0.45, 0.0001)
	assert_almost_eq(float(poison["duration"]), 2.0, 0.0001)
	assert_almost_eq(float(shock["count"]), 4.0, 0.0001)
	assert_almost_eq(float(trigger_params[&"explode"][&"radius"]), 112.0, 0.0001)
	assert_almost_eq(float(trigger_params[&"lightning"][&"count"]), 8.0, 0.0001,
		"Informational aggregate count stops at TRIGGER_ADD_CAPS, not three times three")
	assert_eq(LayerLibrary.layer(&"lightning").count, 3,
		"Live lightning keeps its authored per-layer hop count")
	assert_eq(int(plan["trigger_copy_counts"][&"lightning"]), 3)
	var summary := WeaveVolley.summary(stack, plan)
	assert_string_contains(summary, "Active:")
	assert_string_contains(summary, LayerLibrary.layer(&"spread").display_name)
	assert_string_contains(summary, LayerLibrary.layer(&"wave").display_name)
	var restored := LayerStack.new()
	restored.from_dict(stack.to_dict())
	assert_eq(restored.to_dict(), stack.to_dict(), "Losing fork/raw copies remain saved")
	assert_eq(restored.stacks_of(&"fork"), 1)
	assert_eq(restored.stacks_of(&"lightning"), 3)
	assert_eq(presenter.resolved_plan(stack, 17)["resolution_key"], plan["resolution_key"])

	# Both builds clamp to five shots. Wave-only keeps its authored 240 speed and
	# 0.85s life rather than the old max-with-base 480/0.85 profile.
	var wave_only := _stack([&"wave"])
	var wave_plan := presenter.resolved_plan(wave_only, 18)
	assert_eq(wave_plan["delivery"], &"wave")
	assert_eq(wave_plan["movement"], &"wave")
	assert_eq(wave_plan["count"], LayerBalance.MAX_VOLLEY)
	assert_almost_eq(float(wave_plan["speed"]), 240.0, 0.0001)
	assert_almost_eq(float(wave_plan["life"]), 0.85, 0.0001)
	_enemy(Vector2(200, 360), 1)
	var spread_sim := LayerSim.new()
	var wave_sim := LayerSim.new()
	assert_almost_eq(spread_sim.fx._copy_scale(&"lightning", plan), 1.7, 0.0001,
		"Three accepted copies use the live 0.35 copy scale independently of the aggregate cap")
	assert_eq(spread_sim.on_shot(Vector2(80, 360), stack, 4.0, 1.0, plan), 5)
	assert_eq(wave_sim.on_shot(Vector2(80, 360), wave_only, 4.0, 1.0, wave_plan), 5)
	assert_almost_eq(spread_sim._pool[0].speed, 620.0, 0.0001)
	assert_almost_eq(wave_sim._pool[0].speed, 240.0, 0.0001)
	for _tick in 40:
		spread_sim.tick(1.0 / 60.0, world, 1.0)
		wave_sim.tick(1.0 / 60.0, world, 1.0)
	assert_gt(float(damage.get(1, 0.0)), 0.0, "Actual selected-family shots deal damage")
	assert_gt(spread_sim.damage_dealt, 0.0)
	assert_gt(wave_sim.damage_dealt, 0.0)
	assert_has(spread_sim.reaction_ids, &"combust")
	var rack: Dictionary = spread_sim._racks[1]
	var burn_dot: Dictionary = rack["burn"]
	assert_almost_eq(float(burn_dot["dps"]), 4.0 * 0.8 * 1.35, 0.0001,
		"Live burn uses its own DPS and the two-copy 0.35 scale, not aggregate params")
	assert_gt(float(burn_dot["left"]), 0.0)
	assert_lte(float(burn_dot["left"]), 1.2,
		"Live burn keeps the authored duration rather than summed durations")


func test_inflight_side_shots_and_children_keep_old_copy_counts_after_a_swap() -> void:
	_enemy(Vector2(200, 360), 1)
	var old_stack := _stack([&"spread", &"burn", &"explode"],
		{&"burn": 2, &"explode": 2})
	var new_stack := _stack([&"beam", &"burn", &"explode"])
	var sim := LayerSim.new()
	var old_plan := WeaveVolley.resolve(old_stack, [], 1)
	var new_plan := WeaveVolley.resolve(new_stack, [], 2)
	assert_gt(sim.on_shot(Vector2(80, 360), old_stack, 4.0, 1.0, old_plan), 0)
	var old_shot := sim._pool[0]
	var old_key: String = old_shot.composition["resolution_key"]
	assert_almost_eq(sim.fx._copy_scale(&"burn", old_shot.composition), 1.35, 0.0001)
	assert_almost_eq(sim.fx._copy_scale(&"explode", old_shot.composition), 1.35, 0.0001)
	sim.fx.child(old_shot, old_shot.vel, 1)
	var child := sim._pool[LayerBalance.MAX_VOLLEY]
	assert_eq(child.composition, old_shot.composition)
	assert_gt(sim.on_shot(Vector2(80, 360), new_stack, 4.0, 1.0, new_plan), 0)
	assert_eq(old_shot.composition["resolution_key"], old_key)
	assert_almost_eq(sim.fx._copy_scale(&"burn", old_shot.composition), 1.35, 0.0001)
	assert_almost_eq(sim.fx._copy_scale(&"burn", new_plan), 1.0, 0.0001)
	assert_eq(child.composition["resolution_key"], old_key)
	assert_true(child.elements.has(&"burn"))
	assert_true(child.triggers.has(&"explode"))
	for _tick in 40:
		sim.tick(1.0 / 60.0, world, 1.0)
	assert_gt(float(damage.get(1, 0.0)), 0.0, "Old and new in-flight shots still execute")
