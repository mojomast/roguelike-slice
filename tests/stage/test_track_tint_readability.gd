extends GutTest
## FIX-TRACKTINT: readability pass for the streamed level 4 and 5 tracks.
## Their mid/near panoramas are bright and busy, so the ship and bullets get
## lost against them. Data only: the default_layers carry a dimming tint.
## Sky and near stay readable, and level 3 keeps its untinted layers.

const TRACK_PATHS: Array[String] = [
	"res://data/levels/tracks/level_4_track.tres",
	"res://data/levels/tracks/level_5_track.tres",
]
const TRACK_3 := "res://data/levels/tracks/level_3_track.tres"

## Mid is the busiest layer: dim it most so bullets read over it.
const MID_MAX_ALPHA := 0.75
const MID_MAX_CHANNEL := 0.7
## Far may fade a little, but must not vanish.
const FAR_MAX_ALPHA := 0.9
## Nothing may go so dark or transparent that the backdrop disappears.
const MIN_ALPHA := 0.6
const MIN_CHANNEL := 0.4


func _track(path: String) -> LevelTrackDef:
	var track := load(path) as LevelTrackDef
	assert_not_null(track, "%s loads" % path)
	return track


func _layer_named(layers: Array[SegmentLayerDef], layer_name: StringName) -> SegmentLayerDef:
	for layer in layers:
		if layer.name == layer_name:
			return layer
	return null


func _max_channel(c: Color) -> float:
	return maxf(c.r, maxf(c.g, c.b))


func test_level4_and_5_mid_layers_dimmed() -> void:
	for path: String in TRACK_PATHS:
		var track := _track(path)
		if track == null:
			continue
		for i in track.size():
			var seg := track.segments[i]
			var layers := track.layers_of(i)
			var mid := _layer_named(layers, &"mid")
			var far := _layer_named(layers, &"far")
			assert_not_null(mid, "%s/%s has a mid layer" % [track.id, seg.id])
			assert_not_null(far, "%s/%s has a far layer" % [track.id, seg.id])
			if mid != null:
				assert_lte(mid.tint.a, MID_MAX_ALPHA,
					"%s/%s mid fades back (alpha %s)" % [track.id, seg.id, mid.tint.a])
				assert_lte(_max_channel(mid.tint), MID_MAX_CHANNEL,
					"%s/%s mid is dimmed (max channel %s)" % [track.id, seg.id, _max_channel(mid.tint)])
			if far != null:
				assert_lte(far.tint.a, FAR_MAX_ALPHA,
					"%s/%s far is not fully opaque (alpha %s)" % [track.id, seg.id, far.tint.a])


func test_sky_and_near_still_visible() -> void:
	for path: String in TRACK_PATHS:
		var track := _track(path)
		if track == null:
			continue
		for i in track.size():
			var seg := track.segments[i]
			for layer in track.layers_of(i):
				assert_gte(layer.tint.a, MIN_ALPHA,
					"%s/%s %s stays opaque enough" % [track.id, seg.id, layer.name])
				assert_gte(_max_channel(layer.tint), MIN_CHANNEL,
					"%s/%s %s stays bright enough" % [track.id, seg.id, layer.name])


func test_level3_tints_unchanged() -> void:
	var track := _track(TRACK_3)
	if track == null:
		return
	for i in track.size():
		for layer in track.layers_of(i):
			assert_eq(layer.tint, Color.WHITE,
				"%s/%s %s stays untinted" % [track.id, track.segments[i].id, layer.name])
