extends GutTest

var parry: ParryWindow


func before_each() -> void:
	parry = ParryWindow.new()


func test_parry_inside_window_reflects() -> void:
	assert_true(parry.press(0.0), "press arms the parry")
	var inside := ParryWindow.WINDOW_S * 0.5
	var result := parry.try_parry(inside, ParryWindow.REFLECTABLE[0])
	assert_true(bool(result["ok"]), "bullet inside the window is parried")
	assert_true(bool(result["reflected"]), "reflectable kind is reflected")
	assert_eq(int(parry.stats()["parries"]), 1)


func test_parry_outside_window_fails() -> void:
	assert_true(parry.press(0.0), "press arms the parry")
	var late := ParryWindow.WINDOW_S + 0.1
	var result := parry.try_parry(late, ParryWindow.REFLECTABLE[0])
	assert_false(bool(result["ok"]), "bullet past the window is not parried")
	assert_false(bool(result["reflected"]), "no reflection when the parry fails")
	assert_false(bool(result["perfect"]), "no perfect when the parry fails")
	assert_eq(int(parry.stats()["parries"]), 0)


func test_parry_cooldown_after_whiff() -> void:
	assert_true(parry.press(0.0), "press arms the parry")
	var late := ParryWindow.WINDOW_S + 0.05
	var missed := parry.try_parry(late, ParryWindow.REFLECTABLE[0])
	assert_false(bool(missed["ok"]), "late bullet whiffs")
	assert_eq(int(parry.stats()["whiffs"]), 1, "whiff is counted")
	assert_false(parry.can_press(late + 0.01), "presses locked right after a whiff")
	assert_false(parry.press(late + 0.01), "press refused during the cooldown")
	var after := late + ParryWindow.WHIFF_COOLDOWN_S + 0.01
	assert_true(parry.can_press(after), "cooldown ends after WHIFF_COOLDOWN_S")
	assert_true(parry.press(after), "press allowed once the cooldown ends")


func test_perfect_parry_counts() -> void:
	assert_true(parry.press(1.0), "press arms the parry")
	var result := parry.try_parry(1.0 + ParryWindow.PERFECT_S * 0.5, ParryWindow.REFLECTABLE[0])
	assert_true(bool(result["ok"]), "perfect press parries")
	assert_true(bool(result["perfect"]), "parry inside PERFECT_S is perfect")
	assert_eq(int(parry.stats()["perfects"]), 1)
	assert_eq(int(parry.stats()["parries"]), 1)
