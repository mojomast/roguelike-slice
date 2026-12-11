class_name GlyphSheet
extends RefCounted
## Bitmap font from the active art set: a glyph sheet PNG plus the
## `<stem>_map.json` the art workers write next to it
## ({"cell": [w, h], "cols": n, "chars": "..."}). Monospaced; characters the
## sheet lacks are tried in upper case, then left blank.

var texture: Texture2D
var cell := Vector2.ONE
var cols := 1
var chars := ""
## Advance as a fraction of the scaled cell width.
var tracking := 0.86


## The sheet for an art key, or null when the art set has no such sheet.
static func from_key(key: String) -> GlyphSheet:
	if key == "":
		return null
	var entry := SkinLibrary.lookup(key)
	if entry.is_empty():
		return null
	var map_path := String(entry.path).get_basename() + "_map.json"
	if not FileAccess.file_exists(map_path):
		return null
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(map_path))
	if not data is Dictionary or not data.has_all(["cell", "cols", "chars"]):
		return null
	var sheet := GlyphSheet.new()
	var tex: Texture2D = entry.texture
	sheet.texture = (tex as CanvasTexture).diffuse_texture if tex is CanvasTexture else tex
	sheet.cell = Vector2(float(data.cell[0]), float(data.cell[1]))
	sheet.cols = maxi(1, int(data.cols))
	sheet.chars = String(data.chars)
	return sheet


func glyph_index(c: String) -> int:
	var i := chars.find(c)
	return i if i >= 0 else chars.find(c.to_upper())


func text_width(text: String, height: float) -> float:
	return text.length() * cell.x * (height / cell.y) * tracking


## Draws `text` with glyphs `rect.size.y` tall inside `rect`.
func draw_text(ci: CanvasItem, rect: Rect2, text: String, color: Color,
		align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT) -> void:
	var h := rect.size.y
	var glyph := Vector2(cell.x * h / cell.y, h)
	var advance := glyph.x * tracking
	var x := rect.position.x
	if align == HORIZONTAL_ALIGNMENT_RIGHT:
		x = rect.end.x - text_width(text, h)
	elif align == HORIZONTAL_ALIGNMENT_CENTER:
		x = rect.position.x + (rect.size.x - text_width(text, h)) * 0.5
	for i in text.length():
		var idx := glyph_index(text[i])
		if idx >= 0:
			var src := Rect2(Vector2(idx % cols, floori(float(idx) / cols)) * cell, cell)
			ci.draw_texture_rect_region(texture, Rect2(Vector2(x - (glyph.x - advance) * 0.5, rect.position.y), glyph),
				src, color)
		x += advance
