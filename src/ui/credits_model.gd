class_name CreditsModel
extends RefCounted
## Credits-roll data model with no drawing. A credits file is plain text:
## "# Section" lines start a section, every other non-blank line is a name in
## the current section. The model turns that into a flat list of lines and
## scrolls a floating top-line offset past them; a screen draws the visible
## slice however it likes.

## Lines scrolled per second at normal speed.
const SCROLL_LINES_PER_S := 2.0
## Speed multiplier while set_fast(true) is on.
const FAST_MULTIPLIER := 4.0
## Heading prefix in the source text.
const HEADING_PREFIX := "#"

var _sections: Array[Dictionary] = []
var _lines: Array[Dictionary] = []
var _offset := 0.0
var _fast := false
var _skipped := false


## Replaces the roll with the contents of `text`. Names before the first
## heading land in an untitled implicit section.
func parse(text: String) -> void:
	_sections.clear()
	_lines.clear()
	_offset = 0.0
	_skipped = false
	var current: Dictionary = {}
	for raw_line in text.split("\n"):
		var line := raw_line.strip_edges()
		if line.is_empty():
			continue
		if line.begins_with(HEADING_PREFIX):
			var title := line.substr(HEADING_PREFIX.length()).strip_edges()
			current = {"title": title, "names": [] as Array[String]}
			_sections.append(current)
			_add_line(title, true)
			continue
		if current.is_empty():
			current = {"title": "", "names": [] as Array[String]}
			_sections.append(current)
		var names: Array[String] = current["names"]
		names.append(line)
		_add_line(line, false)


## Parsed sections, each {title: String, names: Array[String]}.
func sections() -> Array[Dictionary]:
	return _sections.duplicate()


## Number of drawable lines: each heading plus each name.
func total_lines() -> int:
	return _lines.size()


## True while the last line has not reached the top of the roll.
func is_finished() -> bool:
	if _skipped:
		return true
	if _lines.is_empty():
		return true
	return _offset >= float(_lines.size() - 1)


## Advances the scroll offset by `dt` seconds at the current speed.
func tick(dt: float) -> void:
	if is_finished() or dt <= 0.0:
		return
	var speed := SCROLL_LINES_PER_S * (FAST_MULTIPLIER if _fast else 1.0)
	_offset = minf(_offset + dt * speed, float(maxi(0, _lines.size() - 1)))


## Normal or fast scrolling; the multiplier applies to later ticks.
func set_fast(fast: bool) -> void:
	_fast = fast


## Jumps to the final line and marks the roll finished.
func skip() -> void:
	_offset = float(maxi(0, _lines.size() - 1))
	_skipped = true


## The `window` lines starting at the current offset, as
## {text: String, is_heading: bool}. Empty once everything has scrolled past.
func visible_lines(window: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if window <= 0 or _lines.is_empty():
		return out
	var start := clampi(int(floor(_offset)), 0, _lines.size() - 1)
	var end := mini(_lines.size(), start + window)
	for i in range(start, end):
		out.append(_lines[i].duplicate())
	return out


func _add_line(text: String, is_heading: bool) -> void:
	_lines.append({"text": text, "is_heading": is_heading})
