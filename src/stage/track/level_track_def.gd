class_name LevelTrackDef
extends Resource
## A full-length horizontally scrolling level: ordered SegmentDefs laid end
## to end, each with its own parallax layers, terrain, set pieces, waves,
## hooks and music. LevelDef.track points here; a level without a track
## keeps the tiled ParallaxBackdrop.
##
## Units: "distance" is the camera's left edge along the terrain plane in
## logical pixels (1280x720 viewport). It advances at StageDef.scroll_speed
## times the current segment's speed_scale. Art is rendered at ART_SCALE
## (1080 px high for 720 logical). docs/art/LEVEL_TRACK_SPEC.md is the
## renderers' contract and is checked against art_spec().

const VIEW := Vector2(1280.0, 720.0)
const ART_SCALE := 1.5
const ART_HEIGHT := 1080

@export var id: StringName
## Folder holding <segment id>/<layer name>.png (and set piece PNGs).
@export_dir var art_root: String = ""
@export var segments: Array[SegmentDef] = []
## Layers for segments that list none, back to front.
@export var default_layers: Array[SegmentLayerDef] = []
## Painted level tiles stay on screen, and this track does not draw its
## sky/far/mid/near parallax. Those vector layers are opaque, so they cover
## the painted art. Set pieces and terrain still scroll. Off when the track
## art itself is the backdrop (levels 1 and 4).
@export var keep_tiled_backdrop: bool = false
## Extra logical px painted past each STRIP chunk edge. Neighbouring chunks
## overlap by twice this, and the later one fades in across it.
@export var overlap: float = 64.0
## Camera px over which LOOP layers crossfade between segments.
@export var loop_crossfade: float = 384.0
## Camera px past the right edge of the screen that are streamed in early.
@export var lookahead: float = 1024.0
## Camera px behind the left edge kept before a chunk is freed.
@export var keep_behind: float = 128.0
## Play the stage's own waves too (timed from the start of the track).
@export var use_stage_waves: bool = true
## A track commonly outlasts its source stage timeline. The composed stage
## uses this cadence to keep its post-mid-boss regions populated.
@export_range(0.0, 4.0, 0.1) var max_live_wave_gap: float = 3.0


func size() -> int:
	return segments.size()


func start_of(index: int) -> float:
	var x := 0.0
	for i in mini(index, segments.size()):
		x += segments[i].width
	return x


func end_of(index: int) -> float:
	return start_of(index) + segments[index].width


func length() -> float:
	return start_of(segments.size())


## Furthest the camera can scroll: its right edge stops at the track's end.
func max_distance() -> float:
	return maxf(0.0, length() - VIEW.x)


## Segment containing track x (clamped to the first and last).
func segment_at(x: float) -> int:
	if segments.is_empty():
		return -1
	var start := 0.0
	for i in segments.size():
		start += segments[i].width
		if x < start:
			return i
	return segments.size() - 1


func layers_of(index: int) -> Array[SegmentLayerDef]:
	var seg := segments[index]
	return seg.layers if not seg.layers.is_empty() else default_layers


## Every layer name used anywhere, back to front in first-seen order.
func layer_names() -> Array[StringName]:
	var out: Array[StringName] = []
	for i in segments.size():
		for l in layers_of(i):
			if not out.has(l.name):
				out.append(l.name)
	return out


func speed_at(distance: float, base_speed: float) -> float:
	if segments.is_empty():
		return base_speed
	return base_speed * segments[segment_at(distance)].speed_scale


## Seconds to scroll from 0 to `distance` (no boss lock). Pure, so wave
## times are deterministic.
func time_at_distance(distance: float, base_speed: float) -> float:
	var t := 0.0
	var start := 0.0
	for i in segments.size():
		var seg := segments[i]
		var end := start + seg.width
		var last := i == segments.size() - 1
		var stretch := minf(distance, INF if last else end) - start
		if stretch <= 0.0:
			break
		var v := base_speed * seg.speed_scale
		if v <= 0.0:
			return INF
		t += stretch / v
		start = end
	return t


## Distance reached after `seconds` of scrolling (inverse of time_at_distance).
func distance_at_time(seconds: float, base_speed: float) -> float:
	var left := seconds
	var start := 0.0
	for i in segments.size():
		var seg := segments[i]
		var v := base_speed * seg.speed_scale
		var last := i == segments.size() - 1
		if v <= 0.0:
			return start
		var need := INF if last else seg.width / v
		if left <= need:
			return start + left * v
		left -= need
		start += seg.width
	return start


## Index of the boss arena segment, or -1.
func arena_index() -> int:
	for i in segments.size():
		if segments[i].boss_arena:
			return i
	return -1


## When the stage's boss warning should start: the boss then spawns as the
## camera's left edge reaches the arena (or the end of the track).
func boss_warning_time(base_speed: float, warning: float) -> float:
	var a := arena_index()
	var at := start_of(a) if a >= 0 else max_distance()
	return maxf(1.0, time_at_distance(minf(at, max_distance()), base_speed) - warning)


## Seconds into the stage at which segment `index` reaches the right edge of
## the screen (its waves are timed from here).
func arrival_time(index: int, base_speed: float) -> float:
	return time_at_distance(maxf(0.0, start_of(index) - VIEW.x), base_speed)


## The stage the director plays on this track: the stage's own waves (if
## use_stage_waves), every segment's waves shifted to their arrival time,
## and a duration that brings the boss in at the arena. The source stage is
## not modified.
func compose_stage(stage: StageDef) -> StageDef:
	var out := stage.duplicate() as StageDef
	var waves: Array[WaveDef] = []
	if use_stage_waves:
		waves.append_array(stage.waves)
	for i in segments.size():
		var arrive := arrival_time(i, stage.scroll_speed)
		for w in segments[i].waves:
			if w == null:
				continue
			var shifted := w.duplicate() as WaveDef
			shifted.time = arrive + w.time
			waves.append(shifted)
	out.waves = waves
	out.duration = boss_warning_time(stage.scroll_speed, stage.boss_warning_time)
	out.max_live_wave_gap = maxf(stage.max_live_wave_gap, max_live_wave_gap)
	return out


## A STRIP chunk's span in its layer's own scroll space, as (x0, x1). The
## layer is drawn shifted by -factor * distance. The last segment is wider so
## slow layers still fill the screen when the camera stops at the end.
func strip_span(index: int, factor: float) -> Vector2:
	var x0 := factor * start_of(index) - overlap
	var x1 := factor * end_of(index) + overlap
	if index == segments.size() - 1:
		x1 += maxf(0.0, 1.0 - factor) * VIEW.x
	return Vector2(x0, x1)


## Pixel size renderers must hit for a STRIP layer (or terrain at factor 1).
func strip_size_px(index: int, factor: float) -> Vector2i:
	var span := strip_span(index, factor)
	return Vector2i(ceili((span.y - span.x) * ART_SCALE - 0.001), ART_HEIGHT)


func art_path(index: int, file_stem: StringName) -> String:
	return art_root.path_join(String(segments[index].id)).path_join(String(file_stem) + ".png")


func piece_path(index: int, piece: SetPieceDef) -> String:
	return piece.art_path if piece.art_path != "" else art_path(index, piece.id)


## Every file the renderers owe, in track order:
## {segment, layer, path, size: Vector2i, mode, factor, front}.
## LOOP sizes are the minimum (any wider seamless tile works).
func art_spec() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for i in segments.size():
		var seg := segments[i]
		for l in layers_of(i):
			var px := strip_size_px(i, l.factor)
			if l.mode == SegmentLayerDef.Mode.LOOP:
				px = Vector2i(roundi(VIEW.x * ART_SCALE), ART_HEIGHT)
			out.append({"segment": seg.id, "layer": l.name, "path": art_path(i, l.name), "size": px,
				"mode": "loop" if l.mode == SegmentLayerDef.Mode.LOOP else "strip", "factor": l.factor,
				"front": l.front})
		if seg.terrain != null:
			out.append({"segment": seg.id, "layer": &"terrain", "path": art_path(i, &"terrain"),
				"size": strip_size_px(i, 1.0), "mode": "terrain", "factor": 1.0, "front": false})
		for piece in seg.set_pieces:
			if piece.size != Vector2.ZERO:
				out.append({"segment": seg.id, "layer": piece.id, "path": piece_path(i, piece),
					"size": Vector2i(ceili(piece.size.x * ART_SCALE), ceili(piece.size.y * ART_SCALE)),
					"mode": "set_piece", "factor": 1.0, "front": piece.front})
	return out


## Terrain height at a segment boundary: (ceiling, floor); a segment without
## terrain (or without one side) is open there.
static func edge_heights(seg: SegmentDef, at_end: bool) -> Vector2:
	if seg.terrain == null:
		return Vector2(TerrainStrip.OPEN_CEILING, TerrainStrip.OPEN_FLOOR)
	var x := seg.width if at_end else 0.0
	return Vector2(seg.terrain.ceiling_at(x), seg.terrain.floor_at(x))


## Problems with the track's data (empty = valid).
func validate() -> PackedStringArray:
	var errors := PackedStringArray()
	if segments.is_empty():
		errors.append("%s: track has no segments" % id)
		return errors
	var ids := {}
	var arenas := 0
	for i in segments.size():
		var seg := segments[i]
		if seg == null:
			errors.append("%s: segment %d is empty" % [id, i])
			continue
		if ids.has(seg.id):
			errors.append("%s: duplicate segment id %s" % [id, seg.id])
		ids[seg.id] = true
		if seg.width < VIEW.x:
			errors.append("%s/%s: width %d is narrower than the screen" % [id, seg.id, int(seg.width)])
		if layers_of(i).is_empty():
			errors.append("%s/%s: no layers" % [id, seg.id])
		if seg.boss_arena:
			arenas += 1
			if i != segments.size() - 1:
				errors.append("%s/%s: the boss arena must be the last segment" % [id, seg.id])
		if seg.terrain != null:
			for e in seg.terrain.validate(seg.width):
				errors.append("%s/%s: %s" % [id, seg.id, e])
		if i > 0 and segments[i - 1] != null:
			var a := edge_heights(segments[i - 1], true)
			var b := edge_heights(seg, false)
			if a.distance_to(b) > 0.5:
				errors.append("%s: terrain edges of %s and %s don't meet (%s vs %s)" % [id, segments[i - 1].id, seg.id, a, b])
	if arenas > 1:
		errors.append("%s: more than one boss arena" % id)
	return errors
