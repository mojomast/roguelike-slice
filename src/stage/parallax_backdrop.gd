class_name ParallaxBackdrop
extends Node2D
## Parallax2D layers for the active level (LevelDef.backgrounds, back to
## front), or the stage's default four (bg_layer_0..3) when the level lists
## none. Art comes from the level's art set; if no layer has art yet, the
## generated placeholder layers stand in. Depth comes from per-layer
## autoscroll speeds. Re-skins live on skin_changed / level_changed.
## From the boss warning until the next sector, the level's
## boss_backgrounds (if any) crossfade in over the normal layers.
## When the sector plays a LevelTrackDef, a TrackStreamer draws the
## full-length segments and the tiled layers stay hidden, unless the track
## sets keep_tiled_backdrop. Then the painted tiles stay up and the track's
## own parallax is not drawn (set pieces and terrain still are). The boss
## layers still crossfade in over that backdrop, under the terrain and ships.

const FRONT_Z := 35
## Extra pixels above and below so camera shake never reveals the clear colour.
const OVERSCAN := 48.0
const CROSSFADE := 2.0
## Tracked levels draw the boss layers here: over every streamed track layer
## (TrackStreamer.LAYER_Z and up) but under the terrain plane
## (TrackStreamer.TERRAIN_Z) and the ships.
const BOSS_OVERLAY_Z := -50
const FLESH_SHADER := preload("res://src/vfx/gore/shaders/flesh_pulse.gdshader")

var _flesh_mat: ShaderMaterial

@export var ambient_seed: int = 0

var stage: StageDef
var ambient: AmbientDrift
var layers: Array[Parallax2D] = []
## Boss-approach overlay layers on tracked levels (empty on tiled levels).
var boss_layers: Array[Parallax2D] = []
## True while the boss-approach layers are showing.
var boss_set := false
## Streams the level track; null for tiled levels.
var streamer: TrackStreamer
var _sprites: Array[Sprite2D] = []
var _boss_sprites: Array[Sprite2D] = []
var _track_scenery: Array[Node2D] = []
var _brightness := 1.0
var _context: WorldContext


func setup(p_stage: StageDef, track: TrackRuntime = null) -> void:
	stage = p_stage
	_track_scenery.clear()
	if streamer != null:
		streamer.visible = false
		streamer.set_process(false)
		streamer.queue_free()
		streamer = null
	if track != null:
		streamer = TrackStreamer.new()
		streamer.name = "Track"
		add_child(streamer)
		streamer.setup(track)
		# Layer roots persist while chunks stream. Never shade the terrain
		# plane or foreground set pieces that carry collision information.
		for child: Node in streamer.get_children():
			var root := child as Node2D
			if root != null and root.z_index < TrackStreamer.TERRAIN_Z:
				_track_scenery.append(root)
				root.modulate = Color(_brightness, _brightness, _brightness)
	_apply()


func is_tracked() -> bool:
	return streamer != null


func _ready() -> void:
	_context = get_parent().get("ctx") as WorldContext
	EventBus.skin_changed.connect(func(_id: String, _n: String) -> void: _apply())
	EventBus.level_changed.connect(func(_id: StringName, _n: String) -> void: _on_level_changed())
	EventBus.boss_warning.connect(func(_n: String) -> void: show_boss_set(true))
	EventBus.sector_started.connect(func(_i: int, _n: int, _s: String) -> void: show_boss_set(false, false))


func _process(delta: float) -> void:
	var density := 0.0
	if _context != null and is_instance_valid(_context.bullets):
		density = _context.bullets.combat_density()
	var calm := Settings.reduced_motion() or AccessibilityOptions.flashes_reduced()
	# Hold a stable exposure instead of pumping after a mass cancel.
	var target := 0.74 if calm else lerpf(1.0, 0.52, density)
	if AccessibilityOptions.clarity_on():
		target *= 0.68
	var next := move_toward(_brightness, target, delta * (1.2 if target < _brightness else 0.42))
	if next == _brightness:
		return
	_brightness = next
	var shade := Color(next, next, next)
	for root in _track_scenery:
		root.modulate = shade
	for px in layers:
		px.modulate = Color(shade, px.modulate.a)
	for px in boss_layers:
		px.modulate = Color(shade, px.modulate.a)
	if ambient != null:
		ambient.modulate = shade


## A new level means the boss is gone: a tracked level drops its overlay,
## a tiled level keeps swapping layers exactly as before.
func _on_level_changed() -> void:
	if streamer != null:
		boss_set = false
	_apply()


## The layer list in effect (boss set, level, then the stage defaults).
func layer_defs() -> Array[BackgroundLayerDef]:
	var level := LevelLibrary.current()
	if level != null and boss_set and not level.boss_backgrounds.is_empty():
		return level.boss_backgrounds
	if level != null and not level.backgrounds.is_empty():
		return level.backgrounds
	var out: Array[BackgroundLayerDef] = []
	if stage == null:
		return out
	for i in 4:
		var d := BackgroundLayerDef.new()
		d.key = "bg_layer_%d" % i
		d.placeholder = d.key
		d.speed = stage.layer_speeds[i] if i < stage.layer_speeds.size() else 0.0
		d.tint = stage.layer_tints[i] if i < stage.layer_tints.size() else Color.WHITE
		d.front = i == 3
		out.append(d)
	return out


func has_boss_set() -> bool:
	var level := LevelLibrary.current()
	return level != null and not level.boss_backgrounds.is_empty()


## Switches between the normal and boss-approach layers. With `fade`, the new
## layers fade in over the old ones, which are freed once covered. On a
## tracked level the boss layers fade in as an overlay over the streamed
## track instead of replacing it.
func show_boss_set(on: bool, fade: bool = true) -> void:
	if on == boss_set:
		return
	boss_set = on
	if not has_boss_set() or stage == null:
		_apply()
		return
	if streamer != null:
		_apply_boss_overlay(fade and on)
		return
	if not fade:
		_apply()
		return
	var old := layers.duplicate()
	layers.clear()
	_sprites.clear()
	_apply()
	for px: Parallax2D in layers:
		px.modulate.a = 0.0
		create_tween().tween_property(px, "modulate:a", 1.0, CROSSFADE)
	for px: Parallax2D in old:
		var tw := create_tween()
		tw.tween_interval(CROSSFADE)
		tw.tween_callback(px.queue_free)


func _art_filter() -> CanvasItem.TextureFilter:
	var art := SkinLibrary.active_art()
	if art == null:
		var level := LevelLibrary.current()
		art = level.art if level != null else null
	return art.texture_filter if art != null else CanvasItem.TEXTURE_FILTER_LINEAR


func _ensure_layers(count: int) -> void:
	var filter := _art_filter()
	while layers.size() < count:
		var px := Parallax2D.new()
		px.name = "Layer%d" % layers.size()
		px.modulate = Color(_brightness, _brightness, _brightness)
		px.repeat_times = 3
		px.ignore_camera_scroll = false
		px.scroll_scale = Vector2.ONE
		var sprite := Sprite2D.new()
		sprite.centered = false
		sprite.texture_filter = filter
		px.add_child(sprite)
		add_child(px)
		layers.append(px)
		_sprites.append(sprite)


func _ensure_boss_layers(count: int) -> void:
	var filter := _art_filter()
	while boss_layers.size() < count:
		var px := Parallax2D.new()
		px.name = "BossLayer%d" % boss_layers.size()
		px.modulate = Color(_brightness, _brightness, _brightness)
		px.repeat_times = 3
		px.ignore_camera_scroll = false
		px.scroll_scale = Vector2.ONE
		px.z_as_relative = false
		var sprite := Sprite2D.new()
		sprite.centered = false
		sprite.texture_filter = filter
		px.add_child(sprite)
		add_child(px)
		boss_layers.append(px)
		_boss_sprites.append(sprite)


func _keeps_tiled_backdrop() -> bool:
	return streamer != null and streamer.track != null and streamer.track.keep_tiled_backdrop


func _apply() -> void:
	if stage == null:
		return
	_apply_ambient()
	if streamer != null and not _keeps_tiled_backdrop():
		for px in layers:
			px.visible = false
		_apply_boss_overlay(false)
		return
	var defs := layer_defs()
	_ensure_layers(defs.size())
	var default_filter := _art_filter()
	var textures: Array[Texture2D] = []
	var filters: Array[CanvasItem.TextureFilter] = []
	var any_art := false
	for d in defs:
		var entry := SkinLibrary.lookup(d.key)
		var tex: Texture2D = entry.texture if not entry.is_empty() else null
		var filter := int(entry.get("texture_filter", default_filter)) as CanvasItem.TextureFilter
		any_art = any_art or tex != null
		textures.append(tex)
		filters.append(filter)
	var k := (720.0 + OVERSCAN * 2.0) / 720.0
	var back := 0
	for i in layers.size():
		var px := layers[i]
		var sprite := _sprites[i]
		var d: BackgroundLayerDef = defs[i] if i < defs.size() else null
		var tex: Texture2D = textures[i] if d != null else null
		sprite.texture_filter = filters[i] if d != null else default_filter
		if d != null and tex == null and not any_art and d.placeholder != "":
			tex = PlaceholderBackdrops.texture(d.placeholder, 3)
		px.visible = tex != null
		if tex == null:
			continue
		sprite.texture = tex
		sprite.scale = Vector2(1280.0 / tex.get_width(), 720.0 / tex.get_height()) * k
		sprite.position = Vector2(0, -OVERSCAN)
		sprite.modulate = d.tint
		sprite.material = _flesh_material()
		px.repeat_size = Vector2(1280.0 * k, 0)
		px.autoscroll = Vector2(-d.speed, 0)
		# Under a track these must share the track's absolute Z scale, or the
		# streamer's layers (absolute, around -110) paint over the tiles.
		px.z_as_relative = not _keeps_tiled_backdrop()
		px.z_index = FRONT_Z if d.front else -100 + back
		back += 0 if d.front else 1
	if streamer != null:
		_apply_boss_overlay(false)


func _apply_ambient() -> void:
	if ambient == null:
		ambient = AmbientDrift.new()
		ambient.modulate = Color(_brightness, _brightness, _brightness)
		ambient.name = "AmbientDrift"
		add_child(ambient)
	var level := LevelLibrary.current()
	var salt := "ambient:%s" % (String(level.id) if level != null else "none")
	var rng := RandomNumberGenerator.new()
	rng.seed = SeededRng.derive(ambient_seed, salt)
	ambient.setup(SkinLibrary.lookup, rng, level.ambient_count if level != null else 0)


## Draws (or hides) the boss-approach layers over a streamed track. They sit
## behind the terrain and gameplay but over the track's own parallax layers.
func _apply_boss_overlay(fade_in: bool) -> void:
	var level := LevelLibrary.current()
	var defs: Array[BackgroundLayerDef] = []
	if boss_set and level != null:
		defs = level.boss_backgrounds
	_ensure_boss_layers(defs.size())
	var default_filter := _art_filter()
	var textures: Array[Texture2D] = []
	var filters: Array[CanvasItem.TextureFilter] = []
	var any_art := false
	for d in defs:
		var entry := SkinLibrary.lookup(d.key)
		var tex: Texture2D = entry.texture if not entry.is_empty() else null
		var filter := int(entry.get("texture_filter", default_filter)) as CanvasItem.TextureFilter
		any_art = any_art or tex != null
		textures.append(tex)
		filters.append(filter)
	var k := (720.0 + OVERSCAN * 2.0) / 720.0
	var back := 0
	for i in boss_layers.size():
		var px := boss_layers[i]
		var sprite := _boss_sprites[i]
		if i >= defs.size():
			px.visible = false
			continue
		var d: BackgroundLayerDef = defs[i]
		var tex: Texture2D = textures[i]
		sprite.texture_filter = filters[i]
		if tex == null and not any_art and d.placeholder != "":
			tex = PlaceholderBackdrops.texture(d.placeholder, 3)
		px.visible = tex != null
		if tex == null:
			continue
		sprite.texture = tex
		sprite.scale = Vector2(1280.0 / tex.get_width(), 720.0 / tex.get_height()) * k
		sprite.position = Vector2(0, -OVERSCAN)
		sprite.modulate = d.tint
		sprite.material = _flesh_material()
		px.repeat_size = Vector2(1280.0 * k, 0)
		px.autoscroll = Vector2(-d.speed, 0)
		px.z_index = FRONT_Z if d.front else BOSS_OVERLAY_Z + back
		back += 0 if d.front else 1
		if fade_in:
			px.modulate.a = 0.0
			create_tween().tween_property(px, "modulate:a", 1.0, CROSSFADE)
		else:
			px.modulate.a = 1.0


func _flesh_material() -> Material:
	var level := LevelLibrary.current()
	if level == null or level.id != &"level_3":
		return null
	if _flesh_mat == null:
		_flesh_mat = ShaderMaterial.new()
		_flesh_mat.shader = FLESH_SHADER
	return _flesh_mat


func visible_layer_count() -> int:
	var n := 0
	for px in layers:
		if px.visible:
			n += 1
	return n


func visible_boss_layer_count() -> int:
	var n := 0
	for px in boss_layers:
		if px.visible:
			n += 1
	return n
