extends GutTest
## LIVE-BOSSES: the scaled arena is fair. For every boss and every phase the
## movement sweep keeps the hitboxes out of the player's lane, keeps weak points
## and guns on screen, leaves the core reachable, and the entrance survives the
## GameWorld x=1700 cull. Pattern rebalance (telegraph, cooldown, beams) is
## checked as a floor so a re-tune cannot quietly make a bigger boss harsher.

const BOUNDS := Rect2(0, 0, 1280, 720)
const CULL_X := 1700.0
const MIN_LANE_X := 400.0


func _defs() -> Array[BossDef]:
	var out: Array[BossDef] = []
	for res: Resource in ResourceDirectory.load_all("res://data/bosses"):
		if res is BossDef:
			out.append(res as BossDef)
	return out


func _weak_points(def: BossDef) -> Array[Vector3]:
	var k := def.body_scale
	var out: Array[Vector3] = [Vector3(def.core_offset.x * k, def.core_offset.y * k, def.core_radius * k)]
	for part in def.parts:
		out.append(Vector3(part.offset.x * k, part.offset.y * k, part.hitbox_radius * k))
	return out


func test_every_boss_declares_a_player_lane() -> void:
	for def in _defs():
		assert_gte(def.arena_front_x, MIN_LANE_X, "%s keeps at least %d px free" % [def.id, MIN_LANE_X])
		assert_gt(def.muzzle_safe_radius, 0.0, "%s guards point-blank muzzles" % def.id)


func test_authored_sweep_never_enters_the_lane_or_leaves_weak_points_offscreen() -> void:
	for def in _defs():
		var base_y := def.enter_from.y
		for i in def.phases.size():
			var move := def.phases[i].move
			assert_not_null(move, "%s phase %d moves" % [def.id, i])
			var sweep := BossArena.sweep(move, base_y)
			assert_gte(sweep.position.x + def.front_extent(), def.arena_front_x - 1.0,
				"%s phase %d front stays out of the lane" % [def.id, i])
			var yr := BossArena.center_y_range(def, BOUNDS)
			assert_lte(yr.x, yr.y, "%s has room for its weak points on screen" % def.id)
			assert_gte(sweep.position.y, yr.x - 1.0, "%s phase %d sweep top keeps weak points on screen" % [def.id, i])
			assert_lte(sweep.end.y, yr.y + 1.0, "%s phase %d sweep bottom keeps weak points on screen" % [def.id, i])
			for wp in _weak_points(def):
				assert_lte(sweep.end.x + wp.x + wp.z, BOUNDS.end.x, "%s phase %d weak point inside right edge" % [def.id, i])


func test_clamp_is_a_backstop_that_holds_the_lane() -> void:
	for def in _defs():
		var pushed := BossArena.clamp_center(def, Vector2(0.0, -500.0), BOUNDS)
		assert_gte(pushed.x + def.front_extent(), def.arena_front_x - 0.01, "%s clamp holds the lane" % def.id)
		var yr := BossArena.center_y_range(def, BOUNDS)
		assert_gte(pushed.y, yr.x - 0.01, "%s clamp keeps weak points on screen" % def.id)


func test_entrance_and_retreat_stay_inside_the_world_cull() -> void:
	for def in _defs():
		assert_lt(def.enter_from.x, CULL_X, "%s enters below the x=%d cull" % [def.id, int(CULL_X)])
		assert_gt(def.enter_from.x, BOUNDS.end.x, "%s enters from off-screen" % def.id)
		assert_lt(BossBrain.RETREAT_X_CAP, CULL_X, "retreat target stays below the cull")


func test_core_has_a_clear_line_from_the_left() -> void:
	for def in _defs():
		var k := def.body_scale
		var core_y := def.core_offset.y * k
		for i in def.hull_circles.size():
			var c := def.hull_circles[i] * k
			if c.x > def.core_offset.x * k:
				continue
			assert_gt(absf(c.y - core_y), c.z, "%s hull %d does not wall the core from the left" % [def.id, i])


func test_rebalance_floors_for_scaled_bosses() -> void:
	for def in _defs():
		for i in def.phases.size():
			var ph := def.phases[i]
			assert_gte(ph.telegraph, 0.15, "%s phase %d telegraphs its volleys" % [def.id, i])
			if ph.beam_interval > 0.0:
				assert_gte(ph.beam_warning, 0.9, "%s phase %d beam warning" % [def.id, i])
				assert_lte(ph.beam_width, 36.0, "%s phase %d beam is not widened" % [def.id, i])
				assert_gte(ph.beam_spacing, 160.0 if ph.beam_count > 1 else 0.0,
					"%s phase %d beams leave gaps" % [def.id, i])
