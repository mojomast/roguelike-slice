class_name TrackChunk
extends Node2D
## One STRIP layer of one segment, drawn in its layer's scroll space. Shows
## the streamed PNG once loaded, or a captioned placeholder when the file
## doesn't exist. Fades in across its left overlap.

const FADE_SHADER := preload("res://src/stage/track/track_fade.gdshader")

static var _material: ShaderMaterial

var segment_index := 0
var segment: SegmentDef
var layer: SegmentLayerDef
var span := Vector2.ZERO
var path := ""
var texture: Texture2D


static func shared_material() -> ShaderMaterial:
	if _material == null:
		_material = ShaderMaterial.new()
		_material.shader = FADE_SHADER
	return _material


func setup(track: LevelTrackDef, index: int, p_layer: SegmentLayerDef) -> void:
	segment_index = index
	segment = track.segments[index]
	layer = p_layer
	span = track.strip_span(index, layer.factor)
	path = track.art_path(index, layer.name)
	name = "%s_%s" % [segment.id, layer.name]
	material = shared_material()
	set_instance_shader_parameter(&"fade_px", track.overlap * 2.0 if index > 0 else 0.0)
	self_modulate = layer.tint
	TrackArt.request(path)
	_poll()


func width() -> float:
	return span.y - span.x


func has_art() -> bool:
	return TrackArt.exists(path)


func is_placeholder() -> bool:
	return not has_art()


func _process(_delta: float) -> void:
	if texture == null and has_art():
		_poll()


func _poll() -> void:
	texture = TrackArt.fetch(path)
	if texture != null:
		queue_redraw()


func _draw() -> void:
	if texture != null:
		draw_texture_rect(texture, Rect2(0, 0, width(), 720), false)
	elif not has_art():
		TrackPlaceholder.draw_strip(self, segment, layer, width())
