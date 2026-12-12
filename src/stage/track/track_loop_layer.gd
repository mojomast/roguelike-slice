class_name TrackLoopLayer
extends Node2D
## A LOOP layer (usually the sky): a seamless tile repeated across the
## screen and scrolled at its factor. It shows the tile of the segment under
## the camera centre and crossfades to the next one over
## LevelTrackDef.loop_crossfade camera px around the boundary.

var streamer: TrackStreamer
var layer_name: StringName = &"sky"


## (segment a, segment b, weight of b) at a camera distance.
static func blend_at(track: LevelTrackDef, distance: float) -> Vector3:
	var c := distance + LevelTrackDef.VIEW.x * 0.5
	var half := track.loop_crossfade * 0.5
	var a := track.segment_at(c - half)
	var b := track.segment_at(c + half)
	if a == b:
		return Vector3(a, a, 0.0)
	return Vector3(a, b, clampf((c + half - track.start_of(b)) / maxf(track.loop_crossfade, 1.0), 0.0, 1.0))


func _draw() -> void:
	var track := streamer.track
	var blend := blend_at(track, streamer.render_distance)
	_draw_tile(int(blend.x), 1.0)
	if blend.z > 0.0:
		_draw_tile(int(blend.y), blend.z)


func layer_of(index: int) -> SegmentLayerDef:
	for l in streamer.track.layers_of(index):
		if l.name == layer_name:
			return l
	return null


func _draw_tile(index: int, alpha: float) -> void:
	var l := layer_of(index)
	if l == null:
		return
	var seg := streamer.track.segments[index]
	var offset := l.factor * streamer.render_distance
	var tex := streamer.loop_texture(index, l)
	var color := Color(l.tint, l.tint.a * alpha)
	if tex != null:
		var tile := tex.get_width() * 720.0 / tex.get_height()
		var x := -fposmod(offset, tile)
		while x < LevelTrackDef.VIEW.x:
			draw_texture_rect(tex, Rect2(x, 0, tile, 720), false, color)
			x += tile
		return
	if TrackArt.exists(streamer.track.art_path(index, l.name)):
		return
	TrackPlaceholder.draw_gradient(self, Rect2(-8, -48, 1296, 816), seg.sky_top, seg.sky_bottom, alpha)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(String(seg.id) + "stars")
	var shift := fposmod(offset, 1280.0)
	for i in 70:
		var p := Vector2(fposmod(rng.randf() * 1280.0 - shift, 1280.0), rng.randf_range(60, 430))
		draw_rect(Rect2(p, Vector2(2, 2)), Color(1, 1, 1, rng.randf_range(0.15, 0.5) * alpha))
	var text := TrackPlaceholder.caption(seg, l.name, "loop x%.2f" % l.factor)
	var x2 := 24.0 - fposmod(offset, TrackPlaceholder.CAPTION_EVERY)
	while x2 < 1280.0:
		draw_string(TrackPlaceholder.font(), Vector2(x2, TrackPlaceholder.CAPTION_Y[&"sky"]), text,
			HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(seg.accent, 0.6 * alpha))
		x2 += TrackPlaceholder.CAPTION_EVERY
