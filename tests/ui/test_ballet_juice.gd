extends GutTest


func test_phrase_counts_batched_grazes_and_restarts_at_root() -> void:
	var phrase := BalletNotes.new()
	var root_pitch := phrase.graze(1)
	assert_gt(phrase.graze(2), root_pitch)
	phrase.graze(6)
	assert_true(phrase.milestone(), "batched crossing of five")
	phrase.advance(BalletNotes.REST)
	assert_eq(phrase.graze(7), root_pitch)
	assert_eq(phrase.streak, 1)


func test_drive_edges_play_once_and_meter_switches_to_time() -> void:
	var audio := AudioDirector.new()
	var strip := BalletStrip.new()
	add_child_autofree(audio)
	add_child_autofree(strip)
	EventBus.overdrive_changed.emit(50, 0, 0)
	assert_eq(strip.fraction(), 0.5)
	EventBus.overdrive_changed.emit(100, 0, 0)
	assert_eq(audio.plays, 1)
	EventBus.overdrive_changed.emit(0, 240, 0)
	audio._process(0.5)
	EventBus.overdrive_changed.emit(0, 60, 11)
	assert_eq(strip.fraction(), 0.25)
	assert_eq(audio.plays, 2, "tick updates do not retrigger activation")
	EventBus.overdrive_finished.emit(Vector2.ZERO, 11, &"mirror_engine")
	assert_eq(audio.plays, 3)
	assert_string_contains(strip.message, "MIRROR ENGINE")


func test_hud_event_priority_and_direction_survive_cancel_storm() -> void:
	var hud := Hud.new()
	add_child_autofree(hud)
	EventBus.grazed.emit(Vector2.ZERO, 5)
	assert_string_contains(hud.ballet.message, "STREAK")
	EventBus.death_spotlight.emit(Vector2(20, 50), Vector2(-500, 0), &"pellet")
	EventBus.ballet_cancelled.emit(PackedVector2Array([Vector2.ONE]), 900)
	assert_eq(hud.accents.incoming, Vector2.LEFT)
	assert_string_contains(hud.ballet.message, "PELLET")
	EventBus.player_respawned.emit(Vector2.ZERO)
	assert_eq(hud.accents.spot_time, 0.0)


func test_particle_pool_saturates_expires_and_honours_motion_setting() -> void:
	var fx := BalletAccents.new()
	add_child_autofree(fx)
	var saved := Settings.reduced_motion()
	Settings.instance().reduced_motion_enabled = false
	var points := PackedVector2Array()
	points.resize(2000)
	for i in 10:
		EventBus.ballet_cancelled.emit(points, 0)
	assert_eq(fx.live, BalletAccents.CAP)
	fx._process(1.0)
	assert_eq(fx.live, 0)
	EventBus.fusion_ignited.emit(&"solar_lance", Vector2.ONE)
	assert_gt(fx.live, 0)
	Settings.instance().reduced_motion_enabled = true
	fx._process(0.01)
	EventBus.ballet_cancelled.emit(points, 0)
	assert_eq(fx.live, 0)
	Settings.instance().reduced_motion_enabled = saved


func test_materials_are_distinct() -> void:
	assert_ne(BalletAccents.surface(&"shieldbearer"), BalletAccents.surface(&"lancer"))
	assert_ne(BalletAccents.surface(&"clotter"), BalletAccents.surface(&"shieldbearer"))
