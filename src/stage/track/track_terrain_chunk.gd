class_name TrackTerrainChunk
extends Node2D
## The terrain plane of one segment (factor 1, segment-local coordinates):
## ceiling and floor bands, set-piece decorations, and while the segment's
## art is missing, a boundary marker and caption naming the segment. The
## front instance draws only set pieces flagged `front`.

const FLESH_SHADER := preload("res://src/vfx/gore/shaders/flesh_pulse.gdshader")

static var _flesh_mat: ShaderMaterial

var track: LevelTrackDef
var segment_index := 0
var segment: SegmentDef
var front := false
var _terrain_tex: Texture2D
var _pieces: Dictionary = {}


func setup(p_track: LevelTrackDef, index: int, p_front: bool) -> void:
	track = p_track
	segment_index = index
	segment = track.segments[index]
	front = p_front
	name = "%s_%s" % [segment.id, "front" if front else "terrain"]
	material = flesh_material() if track.id == &"level_3_track" else null
	if not front and segment.terrain != null:
		TrackArt.request(terrain_path())
	for piece in segment.set_pieces:
		if piece.front == front and piece.size != Vector2.ZERO:
			TrackArt.request(track.piece_path(index, piece))


## Backdrop and streamed pieces use the same live intensity and pulse settings.
static func flesh_material() -> ShaderMaterial:
	if _flesh_mat == null:
		_flesh_mat = ShaderMaterial.new()
		_flesh_mat.shader = FLESH_SHADER
	update_flesh_options()
	return _flesh_mat


static func update_flesh_options() -> void:
	if _flesh_mat == null:
		return
	var calm := GoreSystem.steady_presentation()
	var amount := GoreSystem.scale()
	if AccessibilityOptions.clarity_on():
		amount *= 0.5
	var motion := 0.0 if calm else 1.0
	if _flesh_mat.get_shader_parameter(&"amount") != amount:
		_flesh_mat.set_shader_parameter(&"amount", amount)
	if _flesh_mat.get_shader_parameter(&"motion") != motion:
		_flesh_mat.set_shader_parameter(&"motion", motion)


func terrain_path() -> String:
	return track.art_path(segment_index, &"terrain")


## True while any of this segment's files are still missing.
func is_placeholder() -> bool:
	for l in track.layers_of(segment_index):
		if not TrackArt.exists(track.art_path(segment_index, l.name)):
			return true
	return false


func _process(_delta: float) -> void:
	var dirty := false
	if not front and segment.terrain != null and _terrain_tex == null and TrackArt.exists(terrain_path()):
		_terrain_tex = TrackArt.fetch(terrain_path())
		dirty = _terrain_tex != null
	for piece in segment.set_pieces:
		if piece.front == front and not _pieces.has(piece.id):
			var p := track.piece_path(segment_index, piece)
			if TrackArt.exists(p):
				var tex := TrackArt.fetch(p)
				if tex != null:
					_pieces[piece.id] = tex
					dirty = true
	if dirty:
		queue_redraw()


func _draw() -> void:
	if not front:
		if is_placeholder():
			_draw_marker()
		if segment.terrain != null:
			_draw_terrain(segment.terrain)
	for piece in segment.set_pieces:
		if piece.front == front and piece.size != Vector2.ZERO:
			_draw_piece(piece)


func _draw_marker() -> void:
	var y := 64.0
	while y < 656.0:
		draw_line(Vector2(0, y), Vector2(0, y + 14.0), Color(segment.accent, 0.35), 2.0)
		y += 28.0
	var title := "%02d  %s  -  %s" % [segment_index + 1, segment.display_name.to_upper(), segment.biome]
	draw_string(TrackPlaceholder.font(), Vector2(14, 122), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 22,
		Color(segment.accent, 0.9))
	draw_string(TrackPlaceholder.font(), Vector2(14, 142), "PLACEHOLDER  %s" % track.art_root.path_join(String(segment.id)),
		HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(segment.accent, 0.6))


func _band(line: PackedVector2Array, edge_y: float) -> PackedVector2Array:
	var pts := line.duplicate()
	pts.append(Vector2(segment.width, edge_y))
	pts.append(Vector2(0, edge_y))
	return pts


func _draw_terrain(strip: TerrainStrip) -> void:
	var m := track.overlap
	for pair in [[strip.ceiling_line, -64.0], [strip.floor_line, 784.0]]:
		var line: PackedVector2Array = pair[0]
		if line.size() < 2:
			continue
		var band := _band(line, pair[1])
		if _terrain_tex != null:
			var uvs := PackedVector2Array()
			for p in band:
				uvs.append(Vector2((p.x + m) / (segment.width + 2.0 * m), p.y / 720.0))
			draw_colored_polygon(band, Color.WHITE, uvs, _terrain_tex)
		else:
			draw_colored_polygon(band, segment.terrain_color)
			_draw_hatch(line, pair[1] < 0.0)
		draw_polyline(line, Color(segment.accent, 0.9), 3.0)


## Diagonal hatching inside a placeholder band so it reads as solid.
func _draw_hatch(line: PackedVector2Array, ceiling: bool) -> void:
	var x := 0.0
	while x < segment.width:
		var edge := TerrainStrip.sample(line, x)
		var a := Vector2(x, edge + (-6.0 if ceiling else 6.0))
		var b := Vector2(x - 40.0, a.y + (-40.0 if ceiling else 40.0))
		if (ceiling and a.y > 6.0) or (not ceiling and a.y < 714.0):
			draw_line(a, b, Color(segment.accent, 0.22), 2.0)
		x += 26.0


func _draw_piece(piece: SetPieceDef) -> void:
	var rect := Rect2(piece.at - piece.size * 0.5, piece.size)
	var tex: Texture2D = _pieces.get(piece.id)
	if tex != null:
		draw_texture_rect(tex, rect, false)
		return
	if TrackArt.exists(track.piece_path(segment_index, piece)):
		return
	draw_rect(rect, Color(segment.silhouette, 0.85))
	draw_rect(rect, Color(segment.accent, 0.8), false, 2.0)
	draw_string(TrackPlaceholder.font(), rect.position + Vector2(8, 18), "SET PIECE  %s" % piece.id,
		HORIZONTAL_ALIGNMENT_LEFT, rect.size.x - 12.0, 12, Color(segment.accent, 0.9))
	if piece.label != "":
		draw_string(TrackPlaceholder.font(), rect.position + Vector2(8, 34), piece.label,
			HORIZONTAL_ALIGNMENT_LEFT, rect.size.x - 12.0, 11, Color(segment.accent, 0.7))
