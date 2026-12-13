extends GutTest
## WEAKPT-1: standalone boss weak-point bookkeeping (cycles, armour, save data).


func test_only_exposed_points_take_damage() -> void:
	var model := WeakPointModel.new()
	model.add_point("left", 30.0, 1.0, 1.0, 0.0)
	model.add_point("right", 30.0, 1.0, 1.0, 1.0)

	assert_true(model.is_exposed("left", 0.5), "the left eye is open at 0.5 s")
	assert_false(model.is_exposed("right", 0.5), "the right eye is still sealed")
	assert_almost_eq(model.hit("right", 10.0, 0.5), 0.0, 0.001,
			"a sealed point absorbs nothing")
	assert_almost_eq(model.hit("left", 10.0, 0.5), 10.0, 0.001,
			"an exposed point takes the hit")
	assert_almost_eq(model.hit("left", 25.0, 0.5), 20.0, 0.001,
			"applied damage clamps to the remaining hp")
	assert_almost_eq(model.hit("left", 10.0, 0.5), 0.0, 0.001,
			"a destroyed point never takes damage again")
	assert_almost_eq(model.hit("missing", 10.0, 0.5), 0.0, 0.001,
			"an unknown id is a no-op")


func test_destroying_all_points_breaks_armor() -> void:
	var model := WeakPointModel.new()
	model.add_point("a", 10.0, 100.0, 0.0)
	model.add_point("b", 5.0, 100.0, 0.0)

	assert_false(model.armor_broken(), "armour holds while both eyes live")
	assert_almost_eq(model.damage_multiplier(), WeakPointModel.ARMORED_MULT, 0.001)

	assert_almost_eq(model.hit("a", 4.0, 0.0), 4.0, 0.001)
	assert_false(model.armor_broken(), "damage alone does not break armour")
	assert_eq(model.destroyed().size(), 0)

	assert_almost_eq(model.hit("a", 100.0, 0.0), 6.0, 0.001,
			"the killing hit only reports the hp that was left")
	assert_false(model.armor_broken(), "the last eye still shields the hull")
	assert_eq(model.destroyed().size(), 1)
	assert_eq(String(model.destroyed()[0]), "a")

	assert_almost_eq(model.hit("b", 5.0, 0.0), 5.0, 0.001)
	assert_true(model.armor_broken(), "downing every eye breaks the armour")
	assert_almost_eq(model.damage_multiplier(), 1.0, 0.001)
	assert_eq(model.destroyed().size(), 2)
	assert_eq(String(model.destroyed()[0]), "a", "destruction order is kept")
	assert_eq(String(model.destroyed()[1]), "b")
	assert_almost_eq(model.hit("b", 10.0, 0.0), 0.0, 0.001,
			"a destroyed point stays inert")


func test_exposure_cycles_on_timer() -> void:
	var model := WeakPointModel.new()
	model.add_point("core", 50.0, 2.0, 1.0, 0.0)
	model.add_point("offset", 50.0, 2.0, 1.0, 1.5)

	model.tick(0.0)
	assert_true(model.is_exposed("core", 0.0), "the cycle opens at phase 0")
	model.tick(1.99)
	assert_true(model.is_exposed("core", 1.99), "still open just before the close")
	model.tick(2.0)
	assert_false(model.is_exposed("core", 2.0), "the cycle closes on the timer")
	model.tick(2.99)
	assert_false(model.is_exposed("core", 2.99), "closed for the full closed span")
	model.tick(3.0)
	assert_true(model.is_exposed("core", 3.0), "the next cycle reopens it")
	assert_true(model.is_exposed("core", 6.0), "the cycle repeats without limit")

	assert_true(model.is_exposed("offset", 0.0), "a phase offset shifts the window")
	assert_false(model.is_exposed("offset", 0.6), "the shifted point closes first")
	assert_true(model.is_exposed("offset", 1.5), "and reopens one cycle later")

	model.add_point("always", 5.0, 10.0, 0.0)
	model.add_point("never", 5.0, 0.0, 10.0)
	model.add_point("dead", 0.0, 10.0, 0.0)
	assert_true(model.is_exposed("always", 12345.0), "no closed span means always open")
	assert_false(model.is_exposed("never", 0.0), "no open span means always sealed")
	assert_false(model.is_exposed("dead", 0.0), "a start-destroyed point is never exposed")


func test_round_trips_through_dict() -> void:
	var model := WeakPointModel.new()
	model.add_point("a", 12.5, 1.0, 2.0, 0.25)
	model.add_point("b", 8.0, 0.75, 1.25, 0.5)

	assert_almost_eq(model.hit("b", 8.0, 0.0), 8.0, 0.001, "b dies on the opening")
	assert_almost_eq(model.hit("a", 4.0, 0.5), 4.0, 0.001, "a is damaged mid-cycle")
	model.tick(3.0)

	var data := model.to_dict()
	var points: Array = data["points"] as Array
	assert_eq(points.size(), 2, "both points serialise")
	var first: Dictionary = points[0] as Dictionary
	assert_eq(String(first["id"]), "a")
	assert_almost_eq(float(first["max_hp"]), 12.5, 0.001)
	assert_almost_eq(float(first["hp"]), 8.5, 0.001)
	assert_almost_eq(float(first["open_s"]), 1.0, 0.001)
	assert_almost_eq(float(first["closed_s"]), 2.0, 0.001)
	assert_almost_eq(float(first["phase_offset_s"]), 0.25, 0.001)
	assert_false(bool(first["destroyed"]))

	var copy := WeakPointModel.new()
	copy.from_dict(data)
	assert_eq(copy.destroyed().size(), 1, "the destroyed eye round-trips")
	assert_eq(String(copy.destroyed()[0]), "b")
	assert_true(copy.is_exposed("a", 0.5), "exposure follows the same cycle")
	assert_false(copy.is_exposed("b", 0.5), "the dead eye stays sealed")
	assert_false(copy.armor_broken(), "one eye still holds the armour")
	assert_almost_eq(copy.damage_multiplier(), WeakPointModel.ARMORED_MULT, 0.001)
	assert_almost_eq(copy.hit("a", 3.0, 0.5), 3.0, 0.001,
			"the restored point takes the same hit")
	assert_almost_eq(model.hit("a", 3.0, 0.5), 3.0, 0.001,
			"the source model and the copy stay in step")
	assert_almost_eq(copy.hit("a", 100.0, 0.5), 5.5, 0.001,
			"the restored hp is no higher than the source's")
	assert_true(copy.armor_broken(), "finishing the copy breaks its armour")
	assert_almost_eq(copy.damage_multiplier(), 1.0, 0.001)
	assert_eq(model.destroyed().size(), 1, "the source is unaffected by the copy")

	var again := WeakPointModel.new()
	again.from_dict(copy.to_dict())
	assert_eq(again.destroyed().size(), 2, "a second round trip keeps every death")
	assert_true(again.armor_broken())
