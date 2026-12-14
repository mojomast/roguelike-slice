class_name TypingView
extends Node
## Render-only LOCK-ON IRIS for typing segments. While a segment is active it
## pushes the camera in on the ship at screen centre, slides cinemascope bars
## in, closes an iris vignette, desaturates the world and slows the background
## parallax. It never touches simulation positions: only the camera rig's
## render-only base_zoom/base_offset and its own CanvasLayer change.
##
## The overlay is built once on setup() so later enter/exit calls only animate.

const PUSH_ZOOM := 1.25
const ENTER_TIME := 0.6
const EXIT_TIME := 0.45
const BAR_HEIGHT := 96.0
const BG_SPEED_ACTIVE := 0.2
const DESATURATE_AMOUNT := 0.6
## Screen centre of the 1280x720 playfield the ship docks to.
const CENTER := Vector2(640, 360)

const BAR_TEXTURE_PATH := "res://assets/ui/typing/letterbox_bar.png"
const IRIS_TEXTURE_PATH := "res://assets/ui/typing/iris_vignette.png"
const DESATURATE_SHADER_PATH := "res://src/typing/view/typing_desaturate.gdshader"
const OVERLAY_LAYER := 20
const BAR_FALLBACK_COLOR := Color(0.02, 0.02, 0.05, 0.96)
const IRIS_FALLBACK_COLOR := Color(0.01, 0.0, 0.03, 1.0)

## Accessibility: keeps a calm cue (letterbox bars and slow background) but
## skips the zoom push, the iris and the desaturation.
var reduced_motion := false
var lead := Vector2.ZERO

var _camera: CameraRig
var _overlay: CanvasLayer
var _top_bar: Control
var _bottom_bar: Control
var _iris: Control
var _desaturate: ColorRect
var _desaturate_material: ShaderMaterial

var _progress := 0.0
var _eased := 0.0
var _entering := false


## Stores the camera and builds the overlay under overlay_parent exactly once.
func setup(camera: CameraRig, overlay_parent: Node) -> void:
	if camera != null:
		_camera = camera
	if overlay_parent == null:
		return
	if _overlay == null:
		_overlay = CanvasLayer.new()
		_overlay.name = "TypingLockOnOverlay"
		_overlay.layer = OVERLAY_LAYER
		overlay_parent.add_child(_overlay)
		_build_children()
	_apply()


func _build_children() -> void:
	_top_bar = _make_bar("TopBar", false)
	_bottom_bar = _make_bar("BottomBar", true)
	_iris = _make_iris()
	_desaturate = _make_desaturate()


func _make_bar(node_name: String, flip_vertical: bool) -> Control:
	if ResourceLoader.exists(BAR_TEXTURE_PATH):
		var texture: Texture2D = load(BAR_TEXTURE_PATH) as Texture2D
		if texture != null:
			var bar := TextureRect.new()
			bar.name = node_name
			bar.texture = texture
			bar.flip_v = flip_vertical
			bar.stretch_mode = TextureRect.STRETCH_SCALE
			bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_overlay.add_child(bar)
			return bar
	var fallback := ColorRect.new()
	fallback.name = node_name
	fallback.color = BAR_FALLBACK_COLOR
	fallback.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.add_child(fallback)
	return fallback


func _make_iris() -> Control:
	if ResourceLoader.exists(IRIS_TEXTURE_PATH):
		var texture: Texture2D = load(IRIS_TEXTURE_PATH) as Texture2D
		if texture != null:
			var iris := TextureRect.new()
			iris.name = "Iris"
			iris.texture = texture
			iris.stretch_mode = TextureRect.STRETCH_SCALE
			iris.mouse_filter = Control.MOUSE_FILTER_IGNORE
			iris.visible = false
			_overlay.add_child(iris)
			return iris
	var fallback := ColorRect.new()
	fallback.name = "Iris"
	fallback.color = IRIS_FALLBACK_COLOR
	fallback.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fallback.visible = false
	_overlay.add_child(fallback)
	return fallback


func _make_desaturate() -> ColorRect:
	var rect := ColorRect.new()
	rect.name = "Desaturate"
	rect.color = Color.WHITE
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.visible = false
	if ResourceLoader.exists(DESATURATE_SHADER_PATH):
		var shader: Shader = load(DESATURATE_SHADER_PATH) as Shader
		if shader != null:
			_desaturate_material = ShaderMaterial.new()
			_desaturate_material.shader = shader
			rect.material = _desaturate_material
	_overlay.add_child(rect)
	return rect


func enter() -> void:
	_entering = true


func exit() -> void:
	_entering = false
	lead = Vector2.ZERO


## Advances the eased 0..1 lock-on progress and applies it to the overlay.
func tick(dt: float) -> void:
	var step := (dt / ENTER_TIME) if _entering else (-dt / EXIT_TIME)
	_progress = clampf(_progress + step, 0.0, 1.0)
	_eased = smoothstep(0.0, 1.0, _progress)
	_apply()


## Eased lock-on strength, 0 (off) .. 1 (fully locked on).
func progress() -> float:
	return _eased


func is_active() -> bool:
	return _entering or _eased > 0.0


## Multiplier for the parallax backdrop: 1.0 normally, BG_SPEED_ACTIVE locked on.
func bg_speed_factor() -> float:
	return lerpf(1.0, BG_SPEED_ACTIVE, _eased)


## Current top and bottom bar positions (top_y, bottom_y) for tests.
func bar_offsets() -> Vector2:
	if _top_bar == null or _bottom_bar == null:
		return Vector2(-BAR_HEIGHT, _viewport_size().y)
	return Vector2(_top_bar.position.y, _bottom_bar.position.y)


func _viewport_size() -> Vector2:
	if _overlay != null and _overlay.is_inside_tree():
		return _overlay.get_viewport().get_visible_rect().size
	return CENTER * 2.0


func _apply() -> void:
	if _camera != null:
		_camera.base_zoom = 1.0 if reduced_motion else lerpf(1.0, PUSH_ZOOM, _eased)
		_camera.base_offset = Vector2.ZERO if reduced_motion else lead * _eased
	if _overlay == null:
		return
	var view_size := _viewport_size()
	var top_y := lerpf(-BAR_HEIGHT, 0.0, _eased)
	var bottom_y := lerpf(view_size.y, view_size.y - BAR_HEIGHT, _eased)
	if _top_bar != null:
		_top_bar.position = Vector2(0.0, top_y)
		_top_bar.size = Vector2(view_size.x, BAR_HEIGHT)
	if _bottom_bar != null:
		_bottom_bar.position = Vector2(0.0, bottom_y)
		_bottom_bar.size = Vector2(view_size.x, BAR_HEIGHT)
	var effect := 0.0 if reduced_motion else _eased * DESATURATE_AMOUNT
	if _iris != null:
		_iris.position = Vector2.ZERO
		_iris.size = view_size
		_iris.modulate.a = effect
		_iris.visible = effect > 0.001
	if _desaturate != null:
		_desaturate.position = Vector2.ZERO
		_desaturate.size = view_size
		_desaturate.visible = effect > 0.001 and _desaturate_material != null \
				and not (VfxBus.profile != null and VfxBus.profile.web_budget)
	if _desaturate_material != null:
		_desaturate_material.set_shader_parameter("amount", effect)
