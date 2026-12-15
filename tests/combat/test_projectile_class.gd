extends GutTest

var parry: ParryWindow


func before_each() -> void:
	parry = ParryWindow.new()


func test_unreflectable_and_cancellable_are_never_reflected() -> void:
	for kind in [ProjectileClass.Kind.UNREFLECTABLE, ProjectileClass.Kind.CANCELLABLE,
			ProjectileClass.Kind.SPECIAL, ProjectileClass.Kind.ABSORBABLE]:
		assert_false(ProjectileClass.can_reflect(kind), "%s is never reflectable" % ProjectileClass.label(kind))
		assert_true(parry.press(0.0), "press arms the parry")
		var result := parry.try_parry(ParryWindow.PERFECT_S * 0.5, "enemy_round", kind)
		assert_true(bool(result["ok"]), "%s still lands inside the window" % ProjectileClass.label(kind))
		assert_false(bool(result["reflected"]), "%s comes back as a reflected shot" % ProjectileClass.label(kind))
	assert_true(ProjectileClass.can_cancel(ProjectileClass.Kind.CANCELLABLE))
	assert_false(ProjectileClass.can_absorb(ProjectileClass.Kind.CANCELLABLE))
	assert_true(ProjectileClass.can_cancel(ProjectileClass.Kind.ABSORBABLE))
	assert_true(ProjectileClass.can_absorb(ProjectileClass.Kind.ABSORBABLE))
	assert_false(ProjectileClass.can_cancel(ProjectileClass.Kind.UNREFLECTABLE))
	assert_false(ProjectileClass.can_absorb(ProjectileClass.Kind.UNREFLECTABLE))
	assert_true(ProjectileClass.can_reflect(ProjectileClass.Kind.REFLECTABLE))
	assert_true(ProjectileClass.can_absorb(ProjectileClass.Kind.REFLECTABLE))


func test_legacy_kind_names_still_reflect() -> void:
	for kind_name in ParryWindow.REFLECTABLE:
		var legacy := ParryWindow.new()
		assert_true(legacy.press(0.0), "press arms the parry")
		var result := legacy.try_parry(ParryWindow.WINDOW_S * 0.5, kind_name)
		assert_true(bool(result["ok"]), "legacy %s is parried" % kind_name)
		assert_true(bool(result["reflected"]), "legacy %s still reflects without a class" % kind_name)
	var plain := ParryWindow.new()
	assert_true(plain.press(0.0), "press arms the parry")
	var other := plain.try_parry(ParryWindow.WINDOW_S * 0.5, "enemy_round")
	assert_true(bool(other["ok"]), "unclassified enemy id is still parried")
	assert_false(bool(other["reflected"]), "unclassified enemy id is not reflected by legacy naming")
