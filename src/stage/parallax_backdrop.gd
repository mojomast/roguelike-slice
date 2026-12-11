class_name ParallaxBackdrop
extends Node2D
## Four Parallax2D layers (bg_layer_0..3) from the active skin, falling back
## to generated placeholder layers. Depth comes from per-layer autoscroll
## speeds. Layer 3 is a foreground strip drawn in front of ships. Re-skins
## live on EventBus.skin_changed.

const LAYERS := 4
const FRONT_Z := 35
## Extra pixels above and below so camera shake never reveals the clear colour.
const OVERSCAN := 48.0

var stage: StageDef
var layers: Array[Parallax2D] = []
var _sprites: Array[Sprite2D] = []


func setup(p_stage: StageDef) -> void:
	stage = p_stage
	if layers.is_empty():
		_build()
	_apply()


func _ready() -> void:
	EventBus.skin_changed.connect(func(_id: String, _n: String) -> void: _apply())


func _build() -> void:
	for i in LAYERS:
		var px := Parallax2D.new()
		px.name = "Layer%d" % i
		px.repeat_size = Vector2(1280, 0)
		px.repeat_times = 3
		px.ignore_camera_scroll = false
		px.scroll_scale = Vector2.ONE
		px.z_index = FRONT_Z if i == LAYERS - 1 else -100 + i
		var sprite := Sprite2D.new()
		sprite.centered = false
		sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		px.add_child(sprite)
		add_child(px)
		layers.append(px)
		_sprites.append(sprite)


func _apply() -> void:
	if stage == null:
		return
	for i in LAYERS:
		var key := "bg_layer_%d" % i
		var entry := SkinLibrary.lookup(key)
		var tex: Texture2D = entry.texture if not entry.is_empty() else PlaceholderBackdrops.texture(key, 3)
		var sprite := _sprites[i]
		sprite.texture = tex
		var k := (720.0 + OVERSCAN * 2.0) / 720.0
		sprite.scale = Vector2(1280.0 / tex.get_width(), 720.0 / tex.get_height()) * k
		sprite.position = Vector2(0, -OVERSCAN)
		layers[i].repeat_size = Vector2(1280.0 * k, 0)
		sprite.modulate = stage.layer_tints[i] if i < stage.layer_tints.size() else Color.WHITE
		layers[i].autoscroll = Vector2(-(stage.layer_speeds[i] if i < stage.layer_speeds.size() else 0.0), 0)
