extends GutTest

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


func after_each() -> void:
	rc.return_to_title()
	main.free()
	get_tree().paused = false
	LevelLibrary.activate(previous)
	WeaveMods.clear_all()


func test_all_ten_acquire_into_active_and_parked_rack_slots_through_real_drafts() -> void:
	var ids := ArchetypeAdmission.ids()
	for slot in WeaponRack.COUNT:
		for index in ids.size():
			var id := ids[index]
			var run := RunState.new(posmod(index - 10, ids.size()))
			run.variety_seed = run.run_seed
			run.sector = 2
			rc.run = run
			rc._show_draft()
			var picker := rc._draft_picker
			if slot != picker.target_slot:
				_swap_slot(picker)
			var card := rc.registry.get_def(StringName("archetype_%s" % id))
			var pick := rc._offer.find(card)
			assert_gte(pick, 0, String(id))
			picker.choose(pick)
			assert_eq(run.rack.slots[slot].archetype_id, id)
			assert_eq(run.rack.slots[slot].upgrade_ids.count(card.id), 1)
			assert_eq(run.rack.slots[1 - slot].archetype_id, &"")
			assert_eq(run.upgrade_ids.has(card.id), slot == run.rack.active)
			assert_eq(rc.state, RunController.State.ROUTE)


func test_parked_evolution_requires_the_correct_slot_and_cannot_install_twice() -> void:
	rc.run = RunState.new(83)
	rc.run.variety_seed = 83
	var build := rc.run.rack.slots[1]
	build.from_capsules.assign([&"homing", &"explode"])
	assert_true(build.install(rc.registry.get_def(&"archetype_mirror_engine")))
	rc._show_draft()
	var picker := rc._draft_picker
	var card := rc.registry.get_def(&"archetype_mirror_engine_parallax_choir")
	var pick := rc._offer.find(card)
	assert_gte(pick, 0)
	if pick < 0:
		return
	assert_true(picker._cards[pick].disabled)
	picker.choose(pick)
	assert_eq(rc.state, RunController.State.DRAFT)
	_swap_slot(picker)
	assert_false(picker._cards[pick].disabled)
	picker.choose(pick)
	assert_eq(rc.state, RunController.State.ROUTE)
	assert_eq(build.evolution_ids, [&"parallax_choir"])
	assert_eq(build.upgrade_ids.count(card.id), 1)
	assert_false(rc.run.upgrade_ids.has(card.id))


func _swap_slot(picker: DraftPicker) -> void:
	var action := InputEventAction.new()
	action.action = &"weapon_swap"
	action.pressed = true
	picker._unhandled_input(action)
