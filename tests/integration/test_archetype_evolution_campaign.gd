extends GutTest
## Controller/draft seam. P5 separately exercises the unshortened campaign.

var main: Node
var rc: RunController
var previous: LevelDef


func before_each() -> void:
	previous = LevelLibrary.current()
	main = load("res://src/core/main.tscn").instantiate()
	add_child(main)
	rc = main.get_node("RunController") as RunController
	rc.profile.read_only = true
	rc.autoplay = false
	rc.tutorial_pending = false
	rc.world.set_physics_process(false)
	rc.start_run(6)
	rc.weapon_access.panel.request_keep()


func after_each() -> void:
	rc.return_to_title()
	main.free()
	get_tree().paused = false
	LevelLibrary.activate(previous)
	WeaveMods.clear_all()


func _choose(card: UpgradeDef) -> void:
	var index := rc._offer.find(card)
	assert_gte(index, 0, String(card.id))
	rc._draft_picker.choose(index)
	assert_eq(rc.state, RunController.State.ROUTE)
	assert_true(rc.run.rack.current().upgrade_ids.has(card.id))


func _tunnel() -> void:
	rc.world.controller.shield_hp = 20
	rc.world.director.time = rc.world.tunnel.enter_at
	rc.world.step(GameWorld.DT)
	var mode := rc.world.tunnel.mode
	assert_not_null(mode)
	if mode == null:
		return
	mode.duration = mode.elapsed + GameWorld.DT
	for tick in 120:
		if rc.world.tunnel.mode == null:
			break
		rc.world.step(GameWorld.DT)
	assert_null(rc.world.tunnel.mode)
	rc.world.step(GameWorld.DT)


func test_real_campaign_acquires_evolution_from_drafts_and_changes_behavior_after_tunnel() -> void:
	var build := rc.run.rack.current()
	assert_has(BuildFamilySelection.families(build), &"delivery")
	rc._show_draft()
	_choose(rc.registry.get_def(&"archetype_mirror_engine"))
	rc.run.sector = 1
	rc._show_draft()
	var modifier := ArchetypeEvolutionPolicy.modifier_offer(rc.run, rc.registry)
	assert_not_null(modifier)
	if modifier == null:
		return
	_choose(modifier)
	rc.run.sector = 2
	rc._show_draft()
	var evolution := ArchetypeEvolutionPolicy.offer(rc.run, rc.registry)
	assert_not_null(evolution)
	if evolution == null:
		return
	_choose(evolution)
	rc.run.sector = 0
	rc._begin_sector()
	_tunnel()
	var executor := rc.world.controller.weapons.archetype_executor
	var mirror := executor.behaviour_for(0) as MirrorEngineBehaviour
	assert_not_null(mirror)
	if mirror != null:
		assert_eq(mirror.evolution_id, evolution.evolution_id)
		assert_eq(mirror.counters().capture_cap, 8 if evolution.evolution_id == &"parallax_choir" else 6)
		var space := rc.world.controller.weapons.horizontal_archetype
		for i in 6:
			space.record_reflection({"id": 100 + i, "interaction": ProjectileClass.Kind.REFLECTABLE,
				"perfect": false, "pos": space.origin()})
		executor.begin_tick(GameWorld.DT, 0)
		executor.fire_main()
		executor.end_tick()
		var expected := &"mirror_lance" if evolution.evolution_id == &"silver_eventide" else &"mirror_echo"
		var matching := 0
		for cause: Dictionary in executor._causes.values():
			if cause.event.effect_id == expected:
				matching += 1
		assert_eq(matching, 1, "the evolved volley actually executed in the returned space")
	var loaded := RunSnapshot.restore(RunSnapshot.capture(rc.run))
	assert_not_null(loaded)
	assert_eq(loaded.rack.current().evolution_ids, build.evolution_ids)
	assert_eq(loaded.rack.current().upgrade_ids.count(evolution.id), 1)


func test_ten_remaining_survive_save_load_and_tunnel_round_trip_without_duplicate_effects() -> void:
	for id in ArchetypeAdmission.ids():
		var build := rc.run.rack.current()
		var card := rc.registry.get_def(StringName("archetype_%s" % id))
		assert_true(build.install(card))
		rc._begin_sector()
		_tunnel()
		var executor := rc.world.controller.weapons.archetype_executor
		assert_not_null(executor.behaviour_for(0), String(id))
		var saved := RunSnapshot.from_json(RunSnapshot.to_json(RunSnapshot.capture(rc.run)))
		var loaded := RunSnapshot.restore(saved)
		assert_not_null(loaded)
		assert_eq(loaded.rack.current().archetype_id, id)
		assert_eq(loaded.rack.current().upgrade_ids.count(card.id), 1)
		var resumed := ArchetypeExecutor.new()
		resumed.bind_rack(loaded.rack, loaded.run_seed)
		assert_true(resumed.budget.drain().is_empty())
		assert_eq(resumed.budget.pending_count(), 0)
		resumed.close(&"test")
