extends GutTest
## FIX-MUSICLEAK: when a MusicDirector leaves the tree it must stop every
## player it owns and clear their streams, so no Ogg playback chain
## (player -> AudioStreamOggVorbis -> OggPacketSequence) outlives the scene.
## A cold boot+quit leaked stage_neon_synthwave.ogg this way.

const STAGE_LOOP := "res://data/music/stage_neon_synthwave.tres"
const STING := "res://data/music/stage_clear.tres"

var _md: MusicDirector


func after_each() -> void:
	AudioServer.set_bus_volume_db(MusicDirector.ensure_bus(), 0.0)


func _owned_players() -> Array[AudioStreamPlayer]:
	var out: Array[AudioStreamPlayer] = []
	out.append_array(_md._loops)
	out.append_array(_md._layer_deck_a)
	out.append_array(_md._layer_deck_b)
	if _md._sting_player != null:
		out.append(_md._sting_player)
	return out


func test_exit_tree_stops_and_clears_all_players() -> void:
	_md = MusicDirector.new()
	add_child(_md)
	var loop: MusicDef = load(STAGE_LOOP)
	var sting: MusicDef = load(STING)
	assert_not_null(loop, "stage loop MusicDef loads")
	assert_not_null(sting, "stage clear MusicDef loads")

	_md.play_loop(loop)
	_md.play_sting(sting)

	var players := _owned_players()
	assert_gt(players.size(), 0, "the director owns at least one player")
	var had_stream := 0
	for p in players:
		if p.stream != null:
			had_stream += 1
	assert_gt(had_stream, 0, "music was actually loaded before teardown")

	remove_child(_md)

	for p in players:
		assert_false(p.playing, "player is stopped after leaving the tree")
		assert_null(p.stream, "player stream reference is cleared after leaving the tree")

	_md.free()


func test_exit_tree_without_music_is_safe() -> void:
	_md = MusicDirector.new()
	add_child(_md)
	assert_null(_md.current, "fresh director has no current cue")
	_md.free()
	pass_test("an idle director frees without raising an error")
