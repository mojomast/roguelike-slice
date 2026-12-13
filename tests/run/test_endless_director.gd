extends GutTest
## ENDLESS-1 contract tests: EndlessDirector is a standalone endless-mode state
## machine. It owns phases, wave escalation and one-shot spawn/shop requests;
## no scene tree, gameplay node or random source is involved.

const DT := 0.1
const EPS := 0.0001


func test_wave_index_advances_and_intermission_cycles() -> void:
	var director := EndlessDirector.new()
	assert_eq(director.wave_index, 0, "endless mode starts at wave 0")
	assert_eq(director.phase_name(), "WAVE", "wave 0 starts in WAVE")

	var spawn := director.tick(DT, 0)
	assert_eq(_ed_request(spawn), "spawn_wave", "the first tick requests a wave spawn")
	assert_eq(_ed_phase(spawn), "WAVE", "the spawn tick still reports the active wave")
	assert_eq(_ed_wave(spawn), 0, "the spawn tick reports wave 0")

	var fighting := director.tick(DT, 4)
	assert_eq(_ed_phase(fighting), "WAVE", "a wave with enemies stays in WAVE")
	assert_eq(_ed_request(fighting), "", "no request while enemies are alive")

	director.tick(DT, 2)
	var cleared := director.tick(DT, 0)
	assert_eq(_ed_phase(cleared), "CLEARING", "losing the last enemy starts CLEARING")
	assert_eq(_ed_wave(cleared), 0, "clearing does not advance the wave yet")

	var intermission := director.tick(EndlessDirector.CLEAR_HOLD_S, 0)
	assert_eq(_ed_phase(intermission), "INTERMISSION", "the clearing hold ends in INTERMISSION")
	assert_eq(_ed_request(intermission), "", "wave 1 is not a shop wave")
	assert_eq(_ed_wave(intermission), 0, "intermission still belongs to the cleared wave")

	var next_wave := director.tick(EndlessDirector.INTERMISSION_S, 0)
	assert_eq(_ed_phase(next_wave), "WAVE", "the next wave starts after the intermission")
	assert_eq(_ed_request(next_wave), "spawn_wave", "the next wave requests its spawn")
	assert_eq(_ed_wave(next_wave), 1, "intermission advances exactly one wave")

	_finish_wave(director)
	director.tick(EndlessDirector.INTERMISSION_S, 0)
	var shop := _finish_wave(director)
	assert_eq(_ed_phase(shop), "INTERMISSION", "the third wave clears into an intermission")
	assert_eq(_ed_request(shop), "offer_shop", "every SHOP_EVERY waves offers a shop")
	assert_eq(_ed_wave(shop), 2, "the shop offer belongs to wave 2 (zero-based)")

	var stalled := EndlessDirector.new()
	stalled.tick(DT, 0)
	var timed_out := stalled.tick(EndlessDirector.WAVE_TIMEOUT_S, 5)
	assert_eq(_ed_phase(timed_out), "CLEARING",
		"WAVE_TIMEOUT_S clears a wave even with enemies still alive")


func test_escalation_curve_is_monotonic() -> void:
	var last_budget := -1.0
	var last_speed := -1.0
	var last_bullet := -1.0
	for wave in 256:
		var budget := EndlessDirector.budget_for_wave(wave)
		var speed := EndlessDirector.speed_mult_for_wave(wave)
		var bullet := EndlessDirector.bullet_mult_for_wave(wave)

		assert_true(budget > last_budget,
			"budget strictly rises at wave %d (%.4f > %.4f)" % [wave, budget, last_budget])
		assert_true(speed > last_speed,
			"speed strictly rises at wave %d (%.4f > %.4f)" % [wave, speed, last_speed])
		assert_true(bullet > last_bullet,
			"bullet pressure strictly rises at wave %d (%.4f > %.4f)" % [wave, bullet, last_bullet])
		assert_true(budget <= EndlessDirector.BUDGET_CAP + EPS,
			"budget stays under its soft cap at wave %d" % wave)
		assert_true(speed <= EndlessDirector.SPEED_CAP + EPS,
			"speed stays under its soft cap at wave %d" % wave)
		assert_true(bullet <= EndlessDirector.BULLET_CAP + EPS,
			"bullet pressure stays under its soft cap at wave %d" % wave)

		last_budget = budget
		last_speed = speed
		last_bullet = bullet

	assert_almost_eq(EndlessDirector.budget_for_wave(0), EndlessDirector.BASE_BUDGET, EPS,
		"wave 0 uses the baseline budget")
	assert_almost_eq(EndlessDirector.speed_mult_for_wave(0), EndlessDirector.BASE_SPEED_MULT, EPS,
		"wave 0 uses the baseline speed")
	assert_almost_eq(EndlessDirector.bullet_mult_for_wave(0), EndlessDirector.BASE_BULLET_MULT, EPS,
		"wave 0 uses the baseline bullet pressure")
	assert_true(EndlessDirector.budget_for_wave(512) > EndlessDirector.budget_for_wave(256),
		"the curve still climbs late in a long run")
	assert_true(EndlessDirector.budget_for_wave(512) <= EndlessDirector.BUDGET_CAP + EPS,
		"late waves remain bounded by the soft cap")

	var opening := EndlessDirector.new().tick(DT, 0)
	assert_almost_eq(_ed_budget(opening), EndlessDirector.budget_for_wave(0), EPS,
		"tick reports the wave-0 budget")
	assert_almost_eq(_ed_speed(opening), EndlessDirector.speed_mult_for_wave(0), EPS,
		"tick reports the wave-0 speed")
	assert_almost_eq(_ed_bullet(opening), EndlessDirector.bullet_mult_for_wave(0), EPS,
		"tick reports the wave-0 bullet pressure")


func test_state_round_trip() -> void:
	var director := EndlessDirector.new()
	director.tick(DT, 0)
	director.tick(DT, 3)
	director.tick(DT, 0)
	director.tick(EndlessDirector.CLEAR_HOLD_S, 0)
	director.tick(0.4, 0)

	var data := director.to_dict()
	var restored := EndlessDirector.new()
	restored.from_dict(data)

	assert_eq(restored.phase, director.phase, "from_dict restores the phase")
	assert_eq(restored.phase_name(), "INTERMISSION", "the saved snapshot is mid-intermission")
	assert_eq(restored.wave_index, director.wave_index, "from_dict restores the wave index")
	for key in ["phase", "wave_index", "phase_time", "wave_time", "saw_enemies", "spawn_pending"]:
		assert_eq(restored.to_dict()[key], data[key], "from_dict restores %s exactly" % key)

	var original_next := director.tick(DT, 0)
	var restored_next := restored.tick(DT, 0)
	assert_eq(_ed_phase(restored_next), _ed_phase(original_next),
		"a restored director follows the same phase")
	assert_eq(_ed_request(restored_next), _ed_request(original_next),
		"a restored director emits the same request")
	assert_eq(_ed_wave(restored_next), _ed_wave(original_next),
		"a restored director reports the same wave")
	assert_almost_eq(_ed_budget(restored_next), _ed_budget(original_next), EPS,
		"a restored director reports the same budget")
	assert_almost_eq(_ed_speed(restored_next), _ed_speed(original_next), EPS,
		"a restored director reports the same speed")
	assert_almost_eq(_ed_bullet(restored_next), _ed_bullet(original_next), EPS,
		"a restored director reports the same bullet pressure")


func test_boss_every_n_waves() -> void:
	var director := EndlessDirector.new()
	var spawns: Array[Dictionary] = [_ed_summary(director.tick(DT, 0))]
	while director.wave_index < EndlessDirector.BOSS_EVERY * 2:
		_finish_wave(director)
		spawns.append(_ed_summary(director.tick(EndlessDirector.INTERMISSION_S, 0)))

	assert_eq(spawns.size(), EndlessDirector.BOSS_EVERY * 2 + 1,
		"every wave up to the second boss reports a spawn")
	var boss_waves: Array[int] = []
	for index in spawns.size():
		var spawn := spawns[index]
		var wave := int(spawn["wave"])
		assert_eq(wave, index, "waves spawn in ascending order")
		var expected := "spawn_boss" if EndlessDirector.is_boss_wave(wave) else "spawn_wave"
		assert_eq(String(spawn["request"]), expected,
			"wave %d requests %s" % [wave, expected])
		if expected == "spawn_boss":
			boss_waves.append(wave)

	var expected_bosses: Array[int] = [
		EndlessDirector.BOSS_EVERY - 1,
		EndlessDirector.BOSS_EVERY * 2 - 1,
	]
	assert_eq(boss_waves, expected_bosses,
		"the first two bosses land exactly BOSS_EVERY waves apart")


func _finish_wave(director: EndlessDirector) -> Dictionary:
	director.tick(EndlessDirector.WAVE_TIMEOUT_S, 1)
	return director.tick(EndlessDirector.CLEAR_HOLD_S, 1)


func _ed_summary(result: Dictionary) -> Dictionary:
	return {
		"wave": _ed_wave(result),
		"request": _ed_request(result),
		"phase": _ed_phase(result),
		"budget": _ed_budget(result),
	}


func _ed_phase(result: Dictionary) -> String:
	return String(result.get("phase", ""))


func _ed_wave(result: Dictionary) -> int:
	return int(result.get("wave_index", -1))


func _ed_request(result: Dictionary) -> String:
	return String(result.get("request", ""))


func _ed_budget(result: Dictionary) -> float:
	return float(result.get("budget", 0.0))


func _ed_speed(result: Dictionary) -> float:
	return float(result.get("speed_mult", 0.0))


func _ed_bullet(result: Dictionary) -> float:
	return float(result.get("bullet_mult", 0.0))
