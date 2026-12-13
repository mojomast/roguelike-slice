extends GutTest
## LOCKON-1: LockOnModel charges one lock per dwell interval for targets
## inside the reticle, caps total and per-target locks, then releases one
## shot per lock and can forget dead targets.

const RECT := Rect2(Vector2(100, 100), Vector2(200, 200))
const INSIDE := Vector2(180, 160)
const OUTSIDE := Vector2(600, 400)


func _target(id: int, at: Vector2) -> Dictionary:
	return {"id": id, "pos": at}


func test_locks_build_while_target_in_reticle() -> void:
	var model := LockOnModel.new()
	var targets := [_target(1, INSIDE), _target(2, OUTSIDE)]

	var newly := model.hold(LockOnModel.LOCK_INTERVAL_S * 0.5, RECT, targets)
	assert_eq(newly.size(), 0, "half an interval buys nothing")
	assert_eq(model.locked().size(), 0)

	newly = model.hold(LockOnModel.LOCK_INTERVAL_S, RECT, targets)
	assert_eq(newly, [1], "the inside target gains one lock")
	var built: Array = model.locked()
	assert_eq(built.size(), 1, "the outside target never locks")
	assert_eq(int(built[0]["id"]), 1)
	assert_eq(int(built[0]["count"]), 1)

	model.hold(LockOnModel.LOCK_INTERVAL_S, RECT, targets)
	built = model.locked()
	assert_eq(int(built[0]["count"]), 2, "dwell time keeps building locks")


func test_max_locks_and_unique_targets() -> void:
	var model := LockOnModel.new()
	var targets: Array = []
	for i in 6:
		targets.append(_target(i + 1, INSIDE))

	assert_true(6 * LockOnModel.LOCKS_PER_TARGET > LockOnModel.MAX_LOCKS,
		"fixture has more possible locks than the cap")
	var newly := model.hold(LockOnModel.LOCK_INTERVAL_S * 100.0, RECT, targets)
	assert_eq(newly.size(), LockOnModel.MAX_LOCKS, "total locks are capped")

	var seen: Dictionary = {}
	var total := 0
	for entry in model.locked():
		var id: int = int(entry["id"])
		var count: int = int(entry["count"])
		assert_false(seen.has(id), "a target is listed once")
		seen[id] = true
		assert_lte(count, LockOnModel.LOCKS_PER_TARGET, "per-target cap holds")
		total += count
	assert_eq(total, LockOnModel.MAX_LOCKS, "held locks add up to the cap")
	assert_eq(seen.size(), model.locked().size())


func test_release_fires_one_shot_per_lock() -> void:
	var model := LockOnModel.new()
	var newly := model.hold(LockOnModel.LOCK_INTERVAL_S * 2.5, RECT,
		[_target(7, INSIDE)])
	assert_eq(newly.size(), 2, "two intervals buy two locks")

	var shots := model.release()
	assert_eq(shots.size(), 2, "one shot per lock")
	for shot in shots:
		assert_eq(int(shot["target_id"]), 7)
	assert_eq(model.locked().size(), 0, "release clears the locks")
	assert_eq(model.release().size(), 0, "nothing is fired twice")


func test_forget_removes_dead_target() -> void:
	var model := LockOnModel.new()
	var targets := [_target(1, INSIDE), _target(2, INSIDE)]
	model.hold(LockOnModel.LOCK_INTERVAL_S * 2.0, RECT, targets)
	assert_eq(model.locked().size(), 2, "both targets locked")

	model.forget(1)
	var remaining: Array = model.locked()
	assert_eq(remaining.size(), 1, "the dead target is gone")
	assert_eq(int(remaining[0]["id"]), 2)
	assert_eq(int(remaining[0]["count"]), 2, "surviving locks are untouched")

	var shots := model.release()
	assert_eq(shots.size(), 2, "only the survivor's locks fire")
	for shot in shots:
		assert_eq(int(shot["target_id"]), 2)

	model.forget(99)
	assert_eq(model.locked().size(), 0, "forgetting an unknown id is harmless")
