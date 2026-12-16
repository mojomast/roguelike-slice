extends GutTest

const ROUTES: Array[String] = ["", "upper_reef", "storm_conduit", "maintenance"]


class ArtProbe extends SkinDef:
	var requested: Array[String] = []
	var texture := GradientTexture2D.new()

	func lookup(key: String) -> Dictionary:
		requested.append(key)
		return {"texture": texture}


func test_every_region_resolves_its_own_route_materials() -> void:
	for theme: String in RailScenery.THEMES:
		var art: SkinDef = CampaignFlight.art_set(theme)
		var scenery := RailScenery.new()
		scenery.setup(theme, art)
		for route: String in ROUTES:
			for key: String in scenery.route_keys(route):
				if key.is_empty():
					continue
				var entry: Dictionary = art.lookup(key)
				assert_false(entry.is_empty(), "%s / %s / %s" % [theme, route, key])
				assert_not_null(scenery._texture(key), "cached route artwork")
				assert_string_contains(String(entry.get("path", "")), theme, "belongs to the active region")


func test_setup_caches_art_without_reconfiguring_the_supplied_skin() -> void:
	var art := ArtProbe.new()
	art.root_dir = "res://data/art"
	art.search_dirs = PackedStringArray(["res://tests/rearview"])
	art.only_keys = PackedStringArray(["tunnel_far"])
	art.fit_scale = 1.25
	art.fallback = SkinDef.new()
	var fallback: SkinDef = art.fallback
	var scenery := RailScenery.new()
	for theme: String in RailScenery.THEMES:
		scenery.setup(theme, art)
		var calls: int = art.requested.size()
		for route: String in ROUTES:
			for key: String in scenery.route_keys(route):
				if not key.is_empty():
					assert_same(scenery._texture(key), art.texture)
		assert_eq(art.requested.size(), calls, "route changes use cached resources")
	assert_eq(art.root_dir, "res://data/art")
	assert_eq(art.search_dirs, PackedStringArray(["res://tests/rearview"]))
	assert_eq(art.only_keys, PackedStringArray(["tunnel_far"]))
	assert_eq(art.fit_scale, 1.25)
	assert_same(art.fallback, fallback)
	scenery.setup("missing_theme", null)
	assert_null(scenery._texture("tunnel_far"), "missing art still permits solid geometry")
	assert_eq(scenery.route_keys("unknown_route"), scenery.route_keys(""))


func test_wall_bays_cover_depth_continuously_through_wrap_and_near_clipping() -> void:
	for near: float in [RailScenery.NEAR_DEPTH, 3.2]:
		for distance: float in [0.0, 0.01, 6.99, 7.0, 13.999, 14.001, 299.5]:
			var covered: float = near
			for index in RailScenery.BAY_COUNT:
				var bay: Vector2 = RailScenery.bay_depths(index, distance, near)
				if bay.y <= bay.x:
					continue
				assert_almost_eq(bay.x, covered, 0.00001, "no crack between adjacent wall bays")
				# Vector2 components round to float32; GDScript floats are doubles.
				assert_gte(bay.x, near - 0.00001)
				assert_lte(bay.y, RailScenery.FAR_DEPTH + 0.00001)
				covered = bay.y
			assert_eq(covered, RailScenery.FAR_DEPTH)
	var before: Vector2 = RailScenery.bay_depths(2, 6.999)
	var after: Vector2 = RailScenery.bay_depths(1, 7.001)
	assert_almost_eq(before.x - after.x, 0.002, 0.00001, "a world bay keeps moving when its slot wraps")
	assert_almost_eq(before.y - after.y, 0.002, 0.00001)


func test_portal_openings_preserve_the_player_lane_in_every_region() -> void:
	# Include the collision radius and the maximum cosmetic camera follow.
	var clearance: Vector2 = RearViewMode.PLAYER_LIMITS * 1.12 + Vector2.ONE * RearViewMode.PLAYER_RADIUS
	for theme: String in RailScenery.THEMES:
		var scenery := RailScenery.new()
		scenery.setup(theme, null)
		for route: String in ROUTES:
			var opening := PackedVector2Array()
			for corner: Vector2 in scenery._corners:
				opening.append(corner * RailScenery.passage_half_size(route) * 0.94)
			for side_x: int in [-1, 1]:
				for side_y: int in [-1, 1]:
					assert_true(Geometry2D.is_point_in_polygon(clearance * Vector2(side_x, side_y), opening),
						"%s / %s keeps its nearest portal outside the flight envelope" % [theme, route])
