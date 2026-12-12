extends GutTest
## ENM-2B: GroundWalker reads LVL-2's Vector2 terrain_height_at API, falls
## back to floor_y when terrain is NONE, and hops floor gaps.

const WALKER: EnemyDef = preload("res://data/enemies/walker.tres")
const DT := 1.0 / 60.0
const SEGMENT_WIDTH := 2048.0
const CEILING_Y := 100.0

var combat: CombatSpace
var field: BulletField


func before_each() -> void:
	combat = CombatSpace.new()
	field = BulletField.new()
	field.setup(combat)


func after_each() -> void:
	field.dispose()
	field.free()
	combat.dispose()


func _world_with_terrain(floor_line: PackedVector2Array,
		ceiling_line: PackedVector2Array = PackedVector2Array(),
		player_x: float = 200.0) -> WorldContext:
	var strip := TerrainStrip.new()
	strip.floor_line = floor_line
	strip.ceiling_line = ceiling_line
	var seg := SegmentDef.new()
	seg.id = &"test_seg"
	seg.width = SEGMENT_WIDTH
	seg.terrain = strip
	var track := LevelTrackDef.new()
	track.id = &"test_track"
	track.segments = [seg]
	var world := WorldContext.new()
	world.combat = combat
	world.bullets = field
	world.player_pos = Vector2(player_x, 360.0)
	world.track = TrackRuntime.new(track)
	return world


func test_walker_follows_vector2_floor() -> void:
	var floor_line := PackedVector2Array([
		Vector2(0.0, 520.0),
		Vector2(SEGMENT_WIDTH, 600.0),
	])
	var ceiling_line := PackedVector2Array([
		Vector2(0.0, CEILING_Y),
		Vector2(SEGMENT_WIDTH, CEILING_Y),
	])
	var world := _world_with_terrain(floor_line, ceiling_line, 100.0)
	var walker := EnemyFactory.build(WALKER, Vector2(900.0, 300.0))
	add_child_autofree(walker)
	var feet := walker.get_component(GroundWalker) as GroundWalker
	assert_not_null(feet)

	walker.tick(DT, world)
	var start_y := walker.position.y
	var expected_start := world.terrain_height_at(walker.position.x).y
	assert_almost_eq(start_y, expected_start, 0.01, "snaps to the Vector2 floor y")
	assert_lt(start_y, feet.floor_y - 40.0, "uses terrain floor rather than fallback floor_y")
	assert_gt(start_y, CEILING_Y + 100.0, "uses floor (y), not ceiling (x)")

	for i in 120:
		walker.tick(DT, world)
		var expected := world.terrain_height_at(walker.position.x).y
		assert_almost_eq(walker.position.y, expected, 0.01, "hugs the sloped Vector2 floor")
		assert_false(feet.airborne, "does not hop a gentle slope")

	assert_lt(walker.position.y, start_y - 2.0, "climbed the upward slope as it walked left")


func test_walker_falls_back_when_terrain_none() -> void:
	var world := WorldContext.new()
	world.combat = combat
	world.bullets = field
	world.player_pos = Vector2(200.0, 360.0)
	assert_eq(world.terrain_height_at(900.0), TerrainStrip.NONE)

	var walker := EnemyFactory.build(WALKER, Vector2(900.0, 300.0))
	add_child_autofree(walker)
	var feet := walker.get_component(GroundWalker) as GroundWalker
	assert_not_null(feet)

	for i in 60:
		walker.tick(DT, world)
		assert_almost_eq(walker.position.y, feet.floor_y, 0.01,
			"falls back to floor_y when terrain_height_at returns NONE")
		assert_false(feet.airborne, "never hops when there is no terrain")

	var ceiling_only := _world_with_terrain(
		PackedVector2Array(),
		PackedVector2Array([Vector2(0.0, CEILING_Y), Vector2(SEGMENT_WIDTH, CEILING_Y)]),
		200.0)
	assert_eq(ceiling_only.terrain_height_at(900.0).y, TerrainStrip.NONE.y)
	var walker2 := EnemyFactory.build(WALKER, Vector2(900.0, 300.0))
	add_child_autofree(walker2)
	var feet2 := walker2.get_component(GroundWalker) as GroundWalker
	for i in 30:
		walker2.tick(DT, ceiling_only)
		assert_almost_eq(walker2.position.y, feet2.floor_y, 0.01,
			"falls back to floor_y when only a ceiling exists")
		assert_false(feet2.airborne)


func test_walker_hops_floor_gap() -> void:
	var floor_line := PackedVector2Array([
		Vector2(0.0, 540.0),
		Vector2(760.0, 540.0),
		Vector2(770.0, 680.0),
		Vector2(850.0, 680.0),
		Vector2(860.0, 540.0),
		Vector2(SEGMENT_WIDTH, 540.0),
	])
	var world := _world_with_terrain(floor_line, PackedVector2Array(), 200.0)
	var walker := EnemyFactory.build(WALKER, Vector2(900.0, 540.0))
	add_child_autofree(walker)
	var feet := walker.get_component(GroundWalker) as GroundWalker
	assert_not_null(feet)

	walker.tick(DT, world)
	assert_false(feet.airborne, "starts grounded on the upper ledge")
	assert_almost_eq(walker.position.y, 540.0, 0.01)

	var hopped := false
	var landed := false
	var min_y := walker.position.y
	for i in 120:
		walker.tick(DT, world)
		min_y = minf(min_y, walker.position.y)
		if feet.airborne:
			hopped = true
		elif hopped:
			landed = true
			break

	assert_true(hopped, "hops when the real floor drops ahead")
	assert_lt(min_y, 540.0 - 10.0, "arc rises above the ledge")
	assert_true(landed, "lands back on the terrain floor after the hop")
	var expected_ground := world.terrain_height_at(walker.position.x).y
	assert_almost_eq(walker.position.y, expected_ground, 0.01, "settles on the real floor")
