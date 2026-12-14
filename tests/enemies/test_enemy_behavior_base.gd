extends GutTest
## TST-COVER-C: EnemyBehavior is the inert base every enemy AI behaviour
## extends. It holds still, never fires, and every hook is a safe no-op.

const DT := 1.0 / 60.0


func _ctx() -> Dictionary:
	return {
		"pos": Vector2(640, 360),
		"player_pos": Vector2(100, 360),
		"bounds": Rect2(0, 0, 1280, 720),
		"rng": RandomNumberGenerator.new(),
	}


func test_base_behavior_is_inert() -> void:
	var behavior := EnemyBehavior.new()
	behavior.setup({"speed": 999.0, "unknown_key": true})
	behavior.reset()
	behavior._configure()

	var out := behavior.step(_ctx(), DT)
	assert_eq(out, EnemyBehavior.result(Vector2.ZERO, false, false),
		"the base holds still and never fires or finishes")
	assert_eq(out[EnemyBehavior.KEY_VELOCITY], Vector2.ZERO)
	assert_false(bool(out[EnemyBehavior.KEY_FIRE]))
	assert_false(bool(out[EnemyBehavior.KEY_DONE]))

	var again := behavior.step(_ctx(), DT)
	assert_eq(again, out, "later steps stay identical")
