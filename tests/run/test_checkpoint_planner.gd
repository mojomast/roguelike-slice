extends GutTest
## CKPT-1 contract tests: CheckpointPlanner is a pure, standalone decider for
## practice/checkpoint respawns and their penalties.


func test_checkpoints_at_level_boundaries() -> void:
	var planner := CheckpointPlanner.new()

	assert_false(planner.should_checkpoint(0, false, 0),
		"the opening level needs no checkpoint before any room is cleared")
	assert_false(planner.should_checkpoint(0, false, 1),
		"one cleared room is not a checkpoint interval")
	assert_false(planner.should_checkpoint(0, false, CheckpointPlanner.CHECKPOINT_EVERY_ROOMS - 1),
		"the room before the interval is still short")
	assert_true(planner.should_checkpoint(0, false, CheckpointPlanner.CHECKPOINT_EVERY_ROOMS),
		"a checkpoint lands on the room interval inside a level")
	assert_false(planner.should_checkpoint(0, false, CheckpointPlanner.CHECKPOINT_EVERY_ROOMS + 1),
		"the checkpoint is not repeated on the next room")
	assert_true(planner.should_checkpoint(0, false, CheckpointPlanner.CHECKPOINT_EVERY_ROOMS * 2),
		"the interval keeps firing deeper into a long level")

	assert_true(planner.should_checkpoint(1, false, 0),
		"entering a new level is always a level boundary")
	assert_true(planner.should_checkpoint(4, false, 2),
		"a later level boundary does not depend on the room count")


func test_respawn_penalty_scales_with_depth() -> void:
	var planner := CheckpointPlanner.new()

	var fresh := planner.respawn_penalty(0, 0)
	assert_almost_eq(float(fresh["score_mult"]), 1.0, 0.0001,
		"the first checkpoint costs no score")
	assert_almost_eq(float(fresh["hp_fraction"]), 1.0, 0.0001,
		"the first checkpoint costs no health")

	var deeper := planner.respawn_penalty(3, 0)
	assert_lt(float(deeper["score_mult"]), float(fresh["score_mult"]),
		"deeper respawns lose more score")
	assert_lt(float(deeper["hp_fraction"]), float(fresh["hp_fraction"]),
		"deeper respawns start with less health")

	var repeated := planner.respawn_penalty(3, 2)
	assert_lt(float(repeated["score_mult"]), float(deeper["score_mult"]),
		"repeated deaths at one checkpoint cost more score")
	assert_lt(float(repeated["hp_fraction"]), float(deeper["hp_fraction"]),
		"repeated deaths at one checkpoint cost more health")

	var floor_penalty := planner.respawn_penalty(9999, 9999)
	assert_almost_eq(float(floor_penalty["score_mult"]), CheckpointPlanner.MIN_SCORE_MULT,
		0.0001, "the score penalty bottoms out at its floor")
	assert_almost_eq(float(floor_penalty["hp_fraction"]), CheckpointPlanner.MIN_HP_FRACTION,
		0.0001, "the health penalty bottoms out at its floor")
	assert_almost_eq(float(planner.respawn_penalty(-5, -5)["score_mult"]), 1.0, 0.0001,
		"negative depth or deaths never improve past a fresh checkpoint")


func test_no_checkpoint_during_boss() -> void:
	var planner := CheckpointPlanner.new()

	assert_false(planner.should_checkpoint(0, true, CheckpointPlanner.CHECKPOINT_EVERY_ROOMS),
		"a boss fight suppresses the room interval")
	assert_false(planner.should_checkpoint(1, true, 0),
		"a boss fight suppresses even a level boundary")
	assert_false(planner.should_checkpoint(3, true, CheckpointPlanner.CHECKPOINT_EVERY_ROOMS * 3),
		"a boss fight suppresses a deep interval checkpoint")

	assert_true(planner.should_checkpoint(1, false, 0),
		"the same boundary fires once the boss fight ends")


func test_latest_round_trips_through_dict() -> void:
	var planner := CheckpointPlanner.new()
	assert_true(planner.latest().is_empty(),
		"latest() is empty before the first checkpoint")

	planner.record(1, 2)
	planner.record(2, 4)
	var latest := planner.latest()
	assert_eq(int(latest["level_index"]), 2, "latest() reports the newest level")
	assert_eq(int(latest["room_index"]), 4, "latest() reports the newest room")

	latest["room_index"] = 99
	assert_eq(int(planner.latest()["room_index"]), 4,
		"latest() returns a copy callers cannot corrupt")

	var restored := CheckpointPlanner.from_dict(planner.to_dict())
	assert_eq(restored.latest(), planner.latest(),
		"the latest checkpoint survives a to_dict/from_dict round trip")
	assert_eq(restored.to_dict(), planner.to_dict(),
		"the full checkpoint history survives a round trip")

	var empty := CheckpointPlanner.from_dict({})
	assert_true(empty.latest().is_empty(),
		"from_dict tolerates an empty payload")
