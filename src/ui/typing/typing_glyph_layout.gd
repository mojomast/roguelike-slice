class_name TypingGlyphLayout
extends RefCounted
## Pure glyph placement for typing-mode words. Each entry describes one letter:
## its character, baseline origin, state and advance box. No drawing and no
## node state, so the ticker, the word tags and tests all share one layout.

## How the letter relates to the typed progress.
enum GlyphState {
	TYPED,
	NEXT,
	REMAINING,
}


## Lays `text` out left to right from x = 0 on the baseline. TYPED letters are
## before `progress`, NEXT is the letter at `progress`, the rest are REMAINING.
static func layout(text: String, progress: int, font: Font, font_size: int,
		scale: float = 1.0) -> Array:
	var out: Array = []
	if font == null:
		return out
	var size := maxi(1, font_size)
	var safe_scale := maxf(0.0, scale)
	var x := 0.0
	for i in text.length():
		var ch := text.substr(i, 1)
		var cell := font.get_char_size(ch.unicode_at(0), size)
		var advance := cell.x * safe_scale
		var state := GlyphState.REMAINING
		if i < progress:
			state = GlyphState.TYPED
		elif i == progress:
			state = GlyphState.NEXT
		out.append({
			"ch": ch,
			"pos": Vector2(x, 0.0),
			"state": state,
			"size": Vector2(advance, cell.y * safe_scale),
		})
		x += advance
	return out


## Total horizontal span of a layout, including the last letter's advance.
static func width(glyphs: Array) -> float:
	if glyphs.is_empty():
		return 0.0
	var last: Dictionary = glyphs[glyphs.size() - 1]
	var pos: Vector2 = last["pos"]
	var size: Vector2 = last["size"]
	return pos.x + size.x
