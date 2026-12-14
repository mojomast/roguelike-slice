class_name TrackStreamer
extends Node2D
## Streams a LevelTrackDef by distance. Every frame it works out which
## chunks are needed (each STRIP layer of each segment in that layer's own
## scroll space, each segment's terrain plane, and the LOOP tiles around the
## camera), creates the ones coming into range up to `lookahead` px ahead of
## the screen, frees the ones `keep_behind` px behind it, and positions the
## rest. Textures load in the background as chunks are created, so they are
## ready by the time they scroll into view.
##
## Reads TrackRuntime.distance only; it never changes gameplay.

const BASE_Z := -130
const LAYER_Z := -110
const TERRAIN_Z := -20
const FRONT_Z := 35
const VIEW := LevelTrackDef.VIEW

var runtime: TrackRuntime
var track: LevelTrackDef
## Follow runtime.distance every frame (tests drive update() themselves).
var auto_follow := true
## Distance the layers are drawn at (runtime distance, interpolated).
var render_distance := 0.0

var _roots: Dictionary = {}
var _loops: Dictionary = {}
var _terrain_root: Node2D
var _front_root: Node2D
var _strips: Dictionary = {}
var _terrain: Dictionary = {}
var _loop_textures: Dictionary = {}


func setup(p_runtime: TrackRuntime) -> void:
	runtime = p_runtime
	track = runtime.track
	z_index = BASE_Z
	var order := 0
	for layer_name in track.layer_names():
		var sample := _first_layer(layer_name)
		var z := (FRONT_Z + order) if sample.front else (LAYER_Z + order)
		if _uses_loop(layer_name):
			var loop := TrackLoopLayer.new()
			loop.name = "Loop_%s" % layer_name
			loop.streamer = self
			loop.layer_name = layer_name
			loop.z_index = z
			loop.z_as_relative = false
			add_child(loop)
			_loops[layer_name] = loop
		else:
			var root := Node2D.new()
			root.name = "Layer_%s" % layer_name
			root.z_index = z
			root.z_as_relative = false
			add_child(root)
			_roots[layer_name] = root
		order += 1
	_terrain_root = _make_root("Terrain", TERRAIN_Z)
	_front_root = _make_root("FrontPieces", FRONT_Z + 10)
	if track.keep_tiled_backdrop:
		for root: Node2D in _roots.values():
			root.visible = false
		for loop: TrackLoopLayer in _loops.values():
			loop.visible = false
	update(runtime.distance)


func _make_root(n: String, z: int) -> Node2D:
	var root := Node2D.new()
	root.name = n
	root.z_index = z
	root.z_as_relative = false
	add_child(root)
	return root


func _first_layer(layer_name: StringName) -> SegmentLayerDef:
	for i in track.size():
		for l in track.layers_of(i):
			if l.name == layer_name:
				return l
	return null


func _uses_loop(layer_name: StringName) -> bool:
	for i in track.size():
		for l in track.layers_of(i):
			if l.name == layer_name and l.mode == SegmentLayerDef.Mode.LOOP:
				return true
	return false


func _process(_delta: float) -> void:
	if auto_follow and runtime != null:
		var ahead := runtime.speed() * Engine.get_physics_interpolation_fraction() / Engine.physics_ticks_per_second
		update(minf(runtime.distance + ahead, track.max_distance()))


## The chunks are this node's children, so it owns their background loads:
## collect any still pending when the scene goes away.
func _exit_tree() -> void:
	TrackArt.drain()


## Streams and positions everything for a camera distance.
func update(distance: float) -> void:
	render_distance = distance
	for i in track.size():
		for l in track.layers_of(i):
			if l.mode == SegmentLayerDef.Mode.STRIP and _roots.has(l.name):
				_stream_strip(i, l, distance)
		_stream_terrain(i, distance)
	_stream_loops(distance)
	for loop: TrackLoopLayer in _loops.values():
		loop.queue_redraw()
	queue_redraw()


## Layer-space window [left, right] that must be covered at a distance.
func strip_window(factor: float, distance: float) -> Vector2:
	return Vector2(factor * distance - track.keep_behind, factor * distance + VIEW.x + factor * track.lookahead)


func terrain_window(distance: float) -> Vector2:
	return Vector2(distance - track.keep_behind, distance + VIEW.x + track.lookahead)


func _stream_strip(index: int, l: SegmentLayerDef, distance: float) -> void:
	var key := "%d/%s" % [index, l.name]
	var span := track.strip_span(index, l.factor)
	var window := strip_window(l.factor, distance)
	var need := span.y > window.x and span.x < window.y
	var chunk: TrackChunk = _strips.get(key)
	if need and chunk == null:
		chunk = TrackChunk.new()
		chunk.setup(track, index, l)
		_insert_sorted(_roots[l.name], chunk, index)
		_strips[key] = chunk
	elif not need and chunk != null:
		_strips.erase(key)
		chunk.queue_free()
		chunk = null
	if chunk != null:
		chunk.position = Vector2(span.x - l.factor * distance, 0)


func _stream_terrain(index: int, distance: float) -> void:
	var start := track.start_of(index)
	var window := terrain_window(distance)
	var need := track.end_of(index) + track.overlap > window.x and start - track.overlap < window.y
	var pair: Array = _terrain.get(index, [])
	if need and pair.is_empty():
		for front in [false, true]:
			var c := TrackTerrainChunk.new()
			c.setup(track, index, front)
			_insert_sorted(_front_root if front else _terrain_root, c, index)
			pair.append(c)
		_terrain[index] = pair
	elif not need and not pair.is_empty():
		_terrain.erase(index)
		for c: Node in pair:
			c.queue_free()
		pair = []
	for c: TrackTerrainChunk in pair:
		c.position = Vector2(start - distance, 0)


## Keeps the LOOP tiles of the segments around the camera (and the next one
## coming) and lets the rest go.
func _stream_loops(distance: float) -> void:
	if _loops.is_empty():
		return
	var c := distance + VIEW.x * 0.5
	var half := track.loop_crossfade * 0.5
	var wanted := {}
	for x in [c - half, c + half, c + half + track.lookahead]:
		wanted[track.segment_at(x)] = true
	var keep := {}
	for i: int in wanted:
		for l in track.layers_of(i):
			if l.mode == SegmentLayerDef.Mode.LOOP:
				var path := track.art_path(i, l.name)
				keep[path] = true
				if not _loop_textures.has(path) or _loop_textures[path] == null:
					_loop_textures[path] = TrackArt.fetch(path)
	for path in _loop_textures.keys():
		if not keep.has(path):
			_loop_textures.erase(path)


func loop_texture(index: int, l: SegmentLayerDef) -> Texture2D:
	return _loop_textures.get(track.art_path(index, l.name))


func _insert_sorted(root: Node2D, node: Node2D, index: int) -> void:
	root.add_child(node)
	for i in root.get_child_count():
		var other := root.get_child(i)
		if other != node and int(other.get("segment_index")) > index and not other.is_queued_for_deletion():
			root.move_child(node, i)
			return


## Segments with anything streamed in, ascending.
func loaded_segments() -> Array[int]:
	var seen := {}
	for key: String in _strips:
		seen[int(key.get_slice("/", 0))] = true
	for i: int in _terrain:
		seen[i] = true
	var out: Array[int] = []
	for i: int in seen:
		out.append(i)
	out.sort()
	return out


func strip_chunk(index: int, layer_name: StringName) -> TrackChunk:
	return _strips.get("%d/%s" % [index, layer_name])


func terrain_chunk(index: int) -> TrackTerrainChunk:
	var pair: Array = _terrain.get(index, [])
	return pair[0] if not pair.is_empty() else null


func chunk_count() -> int:
	return _strips.size() + _terrain.size()


func loop_layer(layer_name: StringName) -> TrackLoopLayer:
	return _loops.get(layer_name)


func _draw() -> void:
	if track.keep_tiled_backdrop:
		return
	var seg := track.segments[track.segment_at(render_distance + VIEW.x * 0.5)]
	draw_rect(Rect2(-64, -64, VIEW.x + 128, VIEW.y + 128), seg.sky_top.darkened(0.3))
