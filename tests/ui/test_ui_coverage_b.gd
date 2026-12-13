extends GutTest
## Coverage for the UI scripts that no existing test referenced. The only such
## script at the time of writing is src/ui/edge_glow.gd (EdgeGlow), the shared
## screen-edge glow helper. Its geometry and material behaviour is pure and
## headless-safe.

## Draws once so EdgeGlow runs its real draw path on a live CanvasItem.
class _Probe extends Node2D:
	var glow: EdgeGlow
	var draws: int = 0

	func _draw() -> void:
		draws += 1
		glow.draw(self, Rect2(Vector2.ZERO, Vector2(320, 180)), 12.0, Color.RED)


func test_coverage_file_loads_and_runs() -> void:
	assert_true(true)


func test_edge_glow_starts_with_a_four_point_buffer() -> void:
	var glow := EdgeGlow.new()
	assert_eq(glow._pts.size(), 4)
	assert_eq(glow._cols.size(), 4)


func test_edge_glow_additive_material_is_additive_and_unshaded() -> void:
	var mat := EdgeGlow.additive_material()
	assert_not_null(mat)
	assert_eq(mat.blend_mode, CanvasItemMaterial.BLEND_MODE_ADD)
	assert_eq(mat.light_mode, CanvasItemMaterial.LIGHT_MODE_UNSHADED)


func test_edge_glow_draw_skips_invisible_colour_and_hairline() -> void:
	var glow := EdgeGlow.new()
	var node := Node2D.new()
	add_child_autofree(node)
	var before := glow._pts.duplicate()
	glow.draw(node, Rect2(Vector2.ZERO, Vector2(320, 180)), 12.0, Color(1, 0, 0, 0))
	assert_eq(glow._pts, before, "transparent colour draws nothing")
	glow.draw(node, Rect2(Vector2.ZERO, Vector2(320, 180)), 0.5, Color.RED)
	assert_eq(glow._pts, before, "half-pixel band draws nothing")


func test_edge_glow_draws_mitred_bands_inside_the_rect() -> void:
	var probe := _Probe.new()
	probe.glow = EdgeGlow.new()
	add_child_autofree(probe)
	probe.queue_redraw()
	await wait_process_frames(2)
	assert_eq(probe.draws, 1, "draw callback ran")
	var pts := probe.glow._pts
	assert_eq(pts.size(), 4)
	assert_eq(pts[0], Vector2(0, 180), "bottom edge outer left")
	assert_eq(pts[1], Vector2(0, 0), "wraps up the left edge")
	assert_eq(pts[2], Vector2(12, 12), "inner corner is mitred in")
	assert_eq(pts[3], Vector2(12, 168), "inner bottom left is mitred in")
