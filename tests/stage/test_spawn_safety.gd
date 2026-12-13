extends GutTest

const ARENA := Rect2(0.0, 0.0, 1280.0, 720.0)
const HOME_ARENA := Rect2(100.0, 50.0, 1000.0, 600.0)
const SPAWN_SEED := 20260613


func _rng(seed_value: int = SPAWN_SEED) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	return rng


func _assert_inside_with_margin(point: Vector2, arena: Rect2) -> void:
	var left := arena.position.x + SpawnSafety.EDGE_MARGIN
	var top := arena.position.y + SpawnSafety.EDGE_MARGIN
	var right := arena.end.x - SpawnSafety.EDGE_MARGIN
	var bottom := arena.end.y - SpawnSafety.EDGE_MARGIN
	assert_gte(point.x, left - 0.001, "%s respects the left margin" % point)
	assert_lte(point.x, right + 0.001, "%s respects the right margin" % point)
	assert_gte(point.y, top - 0.001, "%s respects the top margin" % point)
	assert_lte(point.y, bottom + 0.001, "%s respects the bottom margin" % point)


func test_spawns_respect_min_distance_from_player() -> void:
	var player := Vector2(320.0, 360.0)
	var velocity := Vector2(140.0, 0.0)
	var min_dist := 160.0
	var lookahead := player + velocity * SpawnSafety.LOOKAHEAD_S
	var points := SpawnSafety.pick(_rng(), ARENA, player, velocity, 8, min_dist)
	assert_eq(points.size(), 8, "one point per requested spawn")
	for point in points:
		assert_gte(point.distance_to(player), min_dist,
			"%s stays clear of the player" % point)
		assert_gte(point.distance_to(lookahead), min_dist,
			"%s stays clear of the player's lookahead" % point)
		assert_true(SpawnSafety.is_safe(point, ARENA, player, velocity, min_dist))


func test_spawns_stay_inside_arena() -> void:
	var player := HOME_ARENA.get_center()
	var points := SpawnSafety.pick(_rng(), HOME_ARENA, player, Vector2(0.0, -60.0), 10)
	assert_eq(points.size(), 10, "one point per requested spawn")
	for point in points:
		assert_true(HOME_ARENA.has_point(point), "%s is inside the arena" % point)
		_assert_inside_with_margin(point, HOME_ARENA)


func test_fallback_when_no_safe_point() -> void:
	var arena := Rect2(0.0, 0.0, 400.0, 400.0)
	var player := Vector2(100.0, 100.0)
	var points := SpawnSafety.pick(_rng(), arena, player, Vector2.ZERO, 1, 10000.0)
	assert_eq(points.size(), 1, "the fallback still returns a point")
	assert_true(points[0].is_equal_approx(Vector2(352.0, 352.0)),
		"falls back to the arena corner farthest from the player")
	assert_false(SpawnSafety.is_safe(points[0], arena, player, Vector2.ZERO, 10000.0),
		"no candidate can satisfy the impossible distance")
	var many := SpawnSafety.pick(_rng(SPAWN_SEED + 1), arena, player, Vector2.ZERO, 3, 10000.0)
	assert_eq(many.size(), 3, "the fallback fills every requested spawn")
	for point in many:
		_assert_inside_with_margin(point, arena)


func test_pick_is_deterministic_for_seed() -> void:
	var player := Vector2(640.0, 360.0)
	var velocity := Vector2(0.0, -90.0)
	var first := SpawnSafety.pick(_rng(99), ARENA, player, velocity, 6)
	var second := SpawnSafety.pick(_rng(99), ARENA, player, velocity, 6)
	assert_eq(first, second, "the same seed reproduces the same spawn points")
	for point in first:
		assert_true(SpawnSafety.is_safe(point, ARENA, player, velocity, SpawnSafety.MIN_DIST))
