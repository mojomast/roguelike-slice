extends GutTest

const TRACK_PATHS: Array[String] = [
	"res://data/levels/tracks/level_3_track.tres",
	"res://data/levels/tracks/level_4_track.tres",
	"res://data/levels/tracks/level_5_track.tres",
]
const LEVEL_ONE_TRACK_PATH := "res://data/levels/tracks/level_1_track.tres"
const LEVEL_ONE_PIECE_IDS: Array[StringName] = [
	&"billboard", &"holo_tower", &"vent_turret", &"stack_light", &"coolant_valve", &"storm_pylon",
]
const PLACED_SEGMENTS := 5
const TOTAL_PIECES := 15
const LANE_TOP := 240.0
const LANE_BOTTOM := 480.0
const MAX_LANE_OVERLAP := 40.0
const TALL_MAX_CENTER_Y := 170.0
const ARCH_MIN_CENTER_Y := 560.0


func _tracks() -> Array[LevelTrackDef]:
	var tracks: Array[LevelTrackDef] = []
	for path in TRACK_PATHS:
		tracks.append(load(path) as LevelTrackDef)
	return tracks


func test_levels_3_to_5_place_all_fifteen_pieces() -> void:
	var total := 0
	for track in _tracks():
		assert_not_null(track)
		if track == null:
			continue
		for i in track.segments.size():
			var pieces := track.segments[i].set_pieces
			assert_eq(pieces.size(), 1 if i < PLACED_SEGMENTS else 0,
				"%s segment %d has its expected decoration count" % [track.id, i + 1])
			for piece in pieces:
				total += 1
				assert_not_null(piece)
				if piece == null:
					continue
				assert_ne(piece.art_path, "", "%s has an explicit PNG path" % piece.id)
				assert_true(FileAccess.file_exists(piece.art_path), "%s exists" % piece.art_path)
				assert_eq(track.piece_path(i, piece), piece.art_path)
				assert_eq(String(piece.id), piece.art_path.get_file().get_basename(), "id is the PNG stem")
				assert_false(piece.front, "%s draws behind ships" % piece.id)
				assert_null(piece.enemy, "%s is decoration only" % piece.id)
				assert_eq(piece.vfx, &"", "%s has no VFX hook" % piece.id)
				assert_eq(piece.event, &"", "%s has no event hook" % piece.id)
				assert_ne(piece.label, "", "%s has a label" % piece.id)
	assert_eq(total, TOTAL_PIECES, "levels 3-5 place all fifteen finished PNGs")


func test_piece_size_matches_png_scale() -> void:
	for track in _tracks():
		for i in PLACED_SEGMENTS:
			for piece in track.segments[i].set_pieces:
				var texture := load(piece.art_path) as Texture2D
				assert_not_null(texture, "%s loads as a texture" % piece.art_path)
				if texture == null:
					continue
				assert_almost_eq(piece.size.x * LevelTrackDef.ART_SCALE, float(texture.get_width()), 1.0,
					"%s logical width uses the 1.5x art scale" % piece.id)
				assert_almost_eq(piece.size.y * LevelTrackDef.ART_SCALE, float(texture.get_height()), 1.0,
					"%s logical height uses the 1.5x art scale" % piece.id)


func test_pieces_keep_ship_lane_clear() -> void:
	for track in _tracks():
		for i in PLACED_SEGMENTS:
			for piece in track.segments[i].set_pieces:
				var top := piece.at.y - piece.size.y * 0.5
				var bottom := piece.at.y + piece.size.y * 0.5
				var overlap := maxf(0.0, minf(bottom, LANE_BOTTOM) - maxf(top, LANE_TOP))
				assert_lte(overlap, MAX_LANE_OVERLAP + 0.001,
					"%s overlaps the ship lane by at most 40 px" % piece.id)
				var id := String(piece.id)
				if id.ends_with("_fall") or id == "steam_plume":
					assert_lte(piece.at.y, TALL_MAX_CENTER_Y, "%s hangs from the top" % piece.id)
				if id.ends_with("_arch") and track.segments[i].terrain == null:
					assert_gte(piece.at.y, ARCH_MIN_CENTER_Y, "%s sits on the floor" % piece.id)


func test_level1_pieces_unchanged() -> void:
	var track := load(LEVEL_ONE_TRACK_PATH) as LevelTrackDef
	assert_not_null(track)
	if track == null:
		return
	var actual_ids: Array[StringName] = []
	for segment in track.segments:
		for piece in segment.set_pieces:
			actual_ids.append(piece.id)
	assert_eq(actual_ids, LEVEL_ONE_PIECE_IDS, "level 1 keeps its original pieces")
	for i in track.segments.size():
		for piece in track.segments[i].set_pieces:
			assert_eq(piece.art_path, "", "%s keeps the implicit art path" % piece.id)
			assert_eq(track.piece_path(i, piece), track.art_path(i, piece.id),
				"%s keeps the original path" % piece.id)
