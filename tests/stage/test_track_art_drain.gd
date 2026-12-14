extends GutTest
## FIX-TRACKLEAK: threaded track loads are tracked and collected. A request
## left pending when the scene is freed leaks its ResourceLoader token, so
## drain() blocks for every outstanding path and forgets it at teardown.

const TRACK_PATH := "res://data/levels/tracks/level_1_track.tres"


func before_each() -> void:
	TrackArt.drain()


func after_each() -> void:
	TrackArt.drain()
	TrackArt.synchronous = false


func test_drain_clears_pending_requests() -> void:
	TrackArt.synchronous = false
	var track: LevelTrackDef = load(TRACK_PATH)
	var far := track.art_path(0, &"far")
	var near := track.art_path(0, &"near")
	assert_true(FileAccess.file_exists(far), "level 1 ships the first segment's far art")
	assert_true(FileAccess.file_exists(near), "level 1 ships the first segment's near art")
	assert_eq(TrackArt.pending_count(), 0, "nothing is pending before the requests")

	TrackArt.request(far)
	TrackArt.request(near)

	assert_eq(TrackArt.pending_count(), 2, "both background loads are tracked")
	TrackArt.drain()
	assert_eq(TrackArt.pending_count(), 0, "drain collects every pending load")
	assert_not_null(TrackArt.fetch(far), "the far texture is ready after drain")
	assert_not_null(TrackArt.fetch(near), "the near texture is ready after drain")


func test_drain_is_idempotent() -> void:
	TrackArt.drain()
	assert_eq(TrackArt.pending_count(), 0, "nothing pending to start with")
	TrackArt.drain()
	assert_eq(TrackArt.pending_count(), 0, "a second drain is a no-op")
