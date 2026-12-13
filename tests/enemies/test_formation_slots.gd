extends GutTest
## CONVOY-1: FormationSlots positions a convoy around a leader. Snake slots
## trail the recorded leader path by a fixed delay; the other shapes use fixed
## offsets. Kills leave gaps until close_gaps(true) packs survivors forward.

const DT := 0.01


func test_slots_follow_leader_path_with_delay() -> void:
	var slots := FormationSlots.new()
	slots.configure("snake", 4, 24.0)
	var leader := Vector2(100.0, 300.0)
	var speed := 60.0
	var now := 0.0
	for n in 150:
		now = float(n) * DT
		leader = Vector2(100.0 + speed * now, 300.0)
		slots.record_leader(leader, now)

	assert_almost_eq(slots.slot_position(0, now).distance_to(leader), 0.0, 0.001,
		"slot 0 sits on the leader")
	for i in range(1, 4):
		var expected := Vector2(100.0 + speed * (now - float(i) * FormationSlots.FOLLOW_DELAY_S), 300.0)
		var got := slots.slot_position(i, now)
		assert_almost_eq(got.x, expected.x, 0.5,
			"slot %d trails the leader path by %d delays" % [i, i])
		assert_almost_eq(got.y, expected.y, 0.001, "slot %d stays on the path" % i)
		assert_true(got.x < leader.x, "slot %d trails behind the leader" % i)


func test_dead_members_close_gaps() -> void:
	var slots := FormationSlots.new()
	slots.configure("line", 5, 40.0)
	slots.record_leader(Vector2(500.0, 300.0), 0.0)
	assert_eq(slots.alive_slots(), [0, 1, 2, 3, 4])

	slots.kill(1)
	slots.kill(3)
	assert_eq(slots.alive_slots(), [0, 2, 4], "kills leave gaps")

	slots.close_gaps(false)
	assert_eq(slots.alive_slots(), [0, 2, 4], "close_gaps(false) keeps the gaps")

	slots.close_gaps(true)
	assert_eq(slots.alive_slots(), [0, 1, 2], "survivors pack into the front slots")
	assert_almost_eq(slots.slot_position(1, 0.0).distance_to(Vector2(540.0, 300.0)), 0.0, 0.001,
		"survivor now holds the second slot")
	assert_almost_eq(slots.slot_position(2, 0.0).distance_to(Vector2(580.0, 300.0)), 0.0, 0.001,
		"survivor now holds the third slot")


func test_formation_shapes() -> void:
	var slots := FormationSlots.new()
	var leader := Vector2(400.0, 300.0)

	slots.configure("line", 5, 30.0)
	slots.record_leader(leader, 10.0)
	assert_almost_eq(slots.slot_position(1, 10.0).distance_to(leader + Vector2(30.0, 0.0)), 0.0, 0.001,
		"line trails straight behind the leader")
	assert_almost_eq(slots.slot_position(3, 10.0).distance_to(leader + Vector2(90.0, 0.0)), 0.0, 0.001)

	slots.configure("v", 5, 30.0)
	slots.record_leader(leader, 10.0)
	assert_almost_eq(slots.slot_position(1, 10.0).distance_to(leader + Vector2(30.0, 30.0)), 0.0, 0.001,
		"v slot 1 sits on one wing")
	assert_almost_eq(slots.slot_position(2, 10.0).distance_to(leader + Vector2(30.0, -30.0)), 0.0, 0.001,
		"v slot 2 mirrors on the other wing")

	slots.configure("ring", 5, 30.0)
	slots.record_leader(leader, 10.0)
	for i in range(1, 5):
		assert_almost_eq(slots.slot_position(i, 10.0).distance_to(leader), 30.0, 0.001,
			"ring slot %d rides the ring" % i)

	slots.configure("snake", 4, 24.0)
	for n in 120:
		slots.record_leader(Vector2(400.0 + float(n) * 4.0, 300.0), 10.0 + float(n) * DT)
	assert_almost_eq(slots.slot_position(0, 10.0 + 119.0 * DT).distance_to(Vector2(400.0 + 119.0 * 4.0, 300.0)), 0.0, 0.001,
		"snake slot 0 is the leader")
	assert_true(slots.slot_position(2, 10.0 + 119.0 * DT).x < slots.slot_position(1, 10.0 + 119.0 * DT).x,
		"snake slots trail in order")


func test_history_is_bounded() -> void:
	var slots := FormationSlots.new()
	slots.configure("snake", 3, 20.0)
	var now := 0.0
	for n in 5000:
		now = float(n) * DT
		slots.record_leader(Vector2(float(n), 0.0), now)

	assert_gt(slots.history_size(), 0, "the history holds recent samples")
	assert_lte(slots.history_size(), FormationSlots.HISTORY_MAX_POINTS,
		"the sample cap bounds the history")
	var window_samples := int(FormationSlots.HISTORY_MAX_S / DT) + 2
	assert_lte(slots.history_size(), window_samples,
		"the age window bounds the history")
