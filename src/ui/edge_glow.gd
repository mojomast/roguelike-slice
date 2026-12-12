class_name EdgeGlow
extends RefCounted
## Screen-edge glow drawing shared by the HUD's full-screen overlays (fever,
## danger). Four mitred trapezoids fade from `color` at the screen edge to
## transparent `thickness` pixels in, so corners never double up and the
## play-area centre is never touched. Reuses its own point/colour arrays, so
## drawing allocates nothing per frame.

var _pts := PackedVector2Array()
var _cols := PackedColorArray()


func _init() -> void:
	_pts.resize(4)
	_cols.resize(4)


## Overlays draw additively, so a material with BLEND_MODE_ADD is shared.
static func additive_material() -> CanvasItemMaterial:
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	mat.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	return mat


## Draws a soft band of `thickness` px around `rect`'s inside edge.
func draw(ci: CanvasItem, rect: Rect2, thickness: float, color: Color) -> void:
	if color.a <= 0.001 or thickness <= 0.5:
		return
	var th := minf(thickness, minf(rect.size.x, rect.size.y) * 0.5)
	var a := rect.position
	var b := Vector2(rect.end.x, rect.position.y)
	var c := rect.end
	var d := Vector2(rect.position.x, rect.end.y)
	var ia := a + Vector2(th, th)
	var ib := b + Vector2(-th, th)
	var ic := c - Vector2(th, th)
	var id := d + Vector2(th, -th)
	var clear := Color(color.r, color.g, color.b, 0.0)
	_cols[0] = color
	_cols[1] = color
	_cols[2] = clear
	_cols[3] = clear
	_band(ci, a, b, ib, ia)
	_band(ci, b, c, ic, ib)
	_band(ci, c, d, id, ic)
	_band(ci, d, a, ia, id)


func _band(ci: CanvasItem, o0: Vector2, o1: Vector2, i1: Vector2, i0: Vector2) -> void:
	_pts[0] = o0
	_pts[1] = o1
	_pts[2] = i1
	_pts[3] = i0
	ci.draw_polygon(_pts, _cols)
