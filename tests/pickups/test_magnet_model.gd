extends GutTest
## MAGNET-1: standalone pickup magnet maths.


func test_pickups_inside_radius_are_pulled() -> void:
	var magnet := MagnetModel.new()
	var player := Vector2(200, 300)
	var drift := Vector2(-70, 0)
	var inside := magnet.velocity_for(Vector2(300, 300), player, 200.0, drift)
	assert_lt(inside.x, 0.0, "an inside pickup is pulled toward the player")
	assert_gt(inside.length(), 0.0, "the pull has some speed")
	assert_ne(inside, drift, "inside the radius the drift is replaced by the pull")
	var outside := magnet.velocity_for(Vector2(500, 300), player, 200.0, drift)
	assert_eq(outside, drift, "outside the radius the pickup keeps its drift")


func test_pull_speed_ramps_with_proximity() -> void:
	var magnet := MagnetModel.new()
	var player := Vector2(200, 300)
	var drift := Vector2.ZERO
	var near := magnet.velocity_for(Vector2(210, 300), player, 200.0, drift)
	var far := magnet.velocity_for(Vector2(399, 300), player, 200.0, drift)
	assert_gt(near.length(), far.length(),
		"the pull is faster the closer the pickup is to the player")
	assert_almost_eq(far.length(), MagnetModel.MIN_PULL,
		MagnetModel.MIN_PULL * 0.1, "the rim pulls at MIN_PULL")
	assert_almost_eq(near.length(), MagnetModel.MAX_PULL,
		MagnetModel.MAX_PULL * 0.1, "next to the player the pull approaches MAX_PULL")


func test_vacuum_mode_pulls_everything() -> void:
	var magnet := MagnetModel.new()
	var player := Vector2(200, 300)
	var drift := Vector2(-70, 0)
	var far_pickup := Vector2(1200, 300)
	magnet.start_vacuum(1.0)
	var pulled := magnet.velocity_for(far_pickup, player, 50.0, drift)
	assert_eq(pulled, Vector2(-MagnetModel.MAX_PULL, 0.0),
		"a vacuum pulls a far pickup at MAX_PULL toward the player")
	magnet.tick(0.5)
	assert_true(magnet.is_vacuum_active(), "the vacuum is still running")
	magnet.tick(0.6)
	assert_false(magnet.is_vacuum_active(), "the vacuum ran out")
	var after := magnet.velocity_for(far_pickup, player, 50.0, drift)
	assert_eq(after, drift, "after the vacuum the far pickup drifts again")


func test_radius_bonus_is_capped() -> void:
	var magnet := MagnetModel.new()
	assert_almost_eq(magnet.effective_radius(100.0), 100.0, 0.001,
		"no bonus leaves the base radius alone")
	magnet.set_radius_bonus(5.0)
	assert_almost_eq(magnet.effective_radius(100.0),
		100.0 * (1.0 + MagnetModel.MAX_BONUS), 0.001,
		"a huge bonus is capped at MAX_BONUS")
	magnet.set_radius_bonus(-2.0)
	assert_almost_eq(magnet.effective_radius(100.0), 100.0, 0.001,
		"a negative bonus cannot shrink the radius below base")
