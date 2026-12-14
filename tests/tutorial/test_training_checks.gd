extends GutTest
## LIVE-TRAINING: a lesson passes only when the live system reports the outcome.


const PROFILE := "user://test_training_checks_profile.cfg"


class Pilot:
	extends RefCounted
	var move := Vector2.ZERO
	var fire := false
	var dash := false
	var parry := false
	var charge := false
	var bomb := false
	var lock_on := false
	var power := false

	func read(_world: WorldContext, _can_activate: bool) -> PlayerIntent:
		var intent := PlayerIntent.new()
		intent.move = move
		intent.fire = fire
		intent.dash = dash
		intent.parry = parry
		intent.charge = charge
		intent.bomb = bomb
		intent.lock_on = lock_on
		intent.power = power
		dash = false
		parry = false
		bomb = false
		power = false
		return intent


func after_each() -> void:
	if FileAccess.file_exists(PROFILE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(PROFILE))


func test_catalog_teaches_every_mechanic() -> void:
	var ids := TutorialCatalog.course_ids()
	for id in ["move", "shoot", "dash", "parry", "charge", "lock_on", "bomb", "swap",
			"mod", "fusion", "essence", "weave", "shield", "type"]:
		assert_true(ids.has(id), "the course teaches %s" % id)
	assert_false(ids.has("stage"), "stage select stays a How to Play drill")


func test_move_and_shoot_pass_on_real_outcomes() -> void:
	var rc := _boot("move")
	var pilot := _pilot(rc)
	pilot.move = Vector2.RIGHT
	_step(rc, 2.0)
	assert_true(rc.tutorial == null or rc.tutorial.current_lesson() != "move")
	rc.free()
	rc = _boot("shoot")
	pilot = _pilot(rc)
	pilot.fire = true
	_step(rc, 4.0)
	assert_true(rc.tutorial == null or rc.tutorial.current_lesson() != "shoot")
	rc.free()


func test_dash_needs_a_real_dash() -> void:
	var rc := _boot("dash")
	var pilot := _pilot(rc)
	_step(rc, 0.6)
	assert_eq(rc.tutorial.current_lesson(), "dash")
	pilot.dash = true
	_step(rc, 0.2)
	assert_ne(rc.tutorial.current_lesson(), "dash")
	rc.free()


func test_charge_and_lock_on_need_real_volleys() -> void:
	var rc := _boot("charge")
	var pilot := _pilot(rc)
	pilot.charge = true
	_step(rc, HoldAction.HOLD_S + 0.4)
	assert_ne(rc.tutorial.current_lesson(), "charge")
	rc.free()
	rc = _boot("lock_on")
	pilot = _pilot(rc)
	rc.world.player.position = Vector2(400, 360)
	pilot.lock_on = true
	_step(rc, 0.5)
	pilot.lock_on = false
	_step(rc, 1.0)
	assert_true(rc.tutorial == null or rc.tutorial.current_lesson() != "lock_on")
	rc.free()


func test_bomb_needs_a_real_detonation() -> void:
	var rc := _boot("bomb")
	var pilot := _pilot(rc)
	_step(rc, 0.6)
	assert_gt(rc.world.bullets.pools[BulletField.Team.ENEMY].count, 0)
	pilot.bomb = true
	_step(rc, 0.3)
	assert_ne(rc.tutorial.current_lesson(), "bomb")
	rc.free()


func test_parry_needs_the_player_to_meet_the_shot() -> void:
	var rc := _boot("parry")
	var pilot := _pilot(rc)
	_step(rc, 0.2)
	rc.world.player.position.y -= 150.0
	pilot.parry = true
	_step(rc, 0.6)
	assert_true(rc.tutorial == null or rc.tutorial.current_lesson() != "parry")
	rc.free()


func test_swap_lesson_changes_the_live_gun() -> void:
	var rc := _boot("swap")
	var pilot := _pilot(rc)
	_step(rc, 0.2)
	rc.tutorial.drills.on_swap_pressed()
	assert_true(rc.tutorial.drills.swap.swapped)
	pilot.fire = true
	_step(rc, 8.0)
	assert_true(rc.tutorial == null or rc.tutorial.current_lesson() != "swap")
	rc.free()


func test_typing_lesson_runs_a_real_segment() -> void:
	var rc := _boot("type")
	_step(rc, 3.2)
	assert_true(rc.world.typing.is_active())
	assert_false(rc.world.typing.carriers.is_empty(), "a practice word is on screen after the dock")
	for _word in TutorialCatalog.TYPE_WORDS:
		if rc.tutorial == null or rc.tutorial.current_lesson() != "type":
			break
		var waited := 0.0
		while rc.world.typing.carriers.is_empty() and waited < 4.0:
			_step(rc, 0.2)
			waited += 0.2
		if rc.world.typing.carriers.is_empty():
			break
		var word := rc.world.typing.carriers[0].word
		for i in word.length():
			var key := InputEventKey.new()
			key.pressed = true
			key.unicode = word.unicode_at(i)
			rc.world.typing.input.handle_event(key)
			rc.world.step(1.0 / 60.0)
	_step(rc, 0.8)
	assert_true(rc.tutorial == null or rc.tutorial.current_lesson() != "type")
	rc.free()


func test_mod_lesson_collects_real_capsules_then_buys() -> void:
	var rc := _boot("mod")
	var pilot := _pilot(rc)
	pilot.move = Vector2.RIGHT
	for _i in 240:
		var bar := rc.tutorial.drills.bar
		if bar.phase == 1:
			pilot.power = true
			pilot.move = Vector2.ZERO
		rc.world.step(1.0 / 60.0)
		if rc.tutorial.current_lesson() != "mod":
			break
	assert_ne(rc.tutorial.current_lesson(), "mod")
	rc.free()


func test_shield_lesson_needs_an_absorbed_hit() -> void:
	var rc := _boot("shield")
	var pilot := _pilot(rc)
	var slot := rc.tutorial.drills.bar.shield_slot
	for _i in 30:
		rc.world.step(1.0 / 60.0)
		if rc.tutorial.drills.bar.power_bar().highlighted() == slot.id:
			break
	pilot.power = true
	_step(rc, 0.4)
	assert_eq(rc.tutorial.drills.bar.phase, 1, "the shield is bought before the shot")
	_step(rc, 10.0)
	assert_true(rc.tutorial == null or rc.tutorial.current_lesson() != "shield")
	rc.free()


func test_ship_cannot_die_in_training() -> void:
	var rc := _boot("move")
	var lives := rc.world.lives
	_step(rc, 0.2)
	rc.world.controller.health.damage(500.0)
	_step(rc, 0.5)
	assert_eq(rc.world.lives, lives)
	assert_false(rc.world.controller.health.is_dead)
	rc.free()


func _boot(lesson: String) -> RunController:
	var main := preload("res://src/core/main.tscn").instantiate()
	add_child(main)
	var rc := main.get_node("RunController") as RunController
	rc.profile = Profile.new()
	rc.profile.path = PROFILE
	rc.profile.tutorial_seen = true
	rc.tutorial_lessons = PackedStringArray([lesson])
	rc.tutorial_pending = true
	rc.world.set_physics_process(false)
	rc.start_run(3)
	return rc


func _pilot(rc: RunController) -> Pilot:
	var filter := rc.world.controller.intent_source as TutorialRange.TutorialIntent
	var pilot := Pilot.new()
	filter.inner = pilot
	return pilot


func _step(rc: RunController, seconds: float) -> void:
	var frames := int(seconds * 60.0)
	for _i in frames:
		rc.world.step(1.0 / 60.0)
