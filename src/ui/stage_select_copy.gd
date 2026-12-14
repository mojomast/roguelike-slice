class_name StageSelectCopy
extends Control
## The tabbed briefing, recon and boss copy. Labels live here so the screen
## only owns input and chrome.

const DISPLAY_FONT := preload("res://assets/fonts/Bungee-Regular.ttf")
const BODY_FONT := preload("res://assets/fonts/ChakraPetch-SemiBold.ttf")
const CYAN := Color(0.45, 1.0, 1.05)
const GOLD := Color(1.0, 0.82, 0.24)

var _layout: Dictionary = {}
var _tag: Label
var _body: Label
var _boss_name: Label
var _boss_line: Label
var _weak: Label
var _recon_names: Array[Label] = []
var _recon_notes: Array[Label] = []
var _hazard_titles: Array[Label] = []
var _hazard_notes: Array[Label] = []


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	name = "Copy"
	_tag = _bind("Tagline", DISPLAY_FONT, 18, GOLD)
	_body = _bind("Briefing", BODY_FONT, 15, Color(0.86, 0.9, 0.96))
	_boss_name = _bind("BossName", DISPLAY_FONT, 22, CYAN)
	_boss_line = _bind("BossLine", BODY_FONT, 14, Color(0.9, 0.84, 0.9))
	_weak = _bind("WeakPoint", BODY_FONT, 14, GOLD)
	for i in 4:
		_recon_names.append(_bind("ReconName%d" % i, DISPLAY_FONT, 14, CYAN))
		_recon_notes.append(_bind("ReconNote%d" % i, BODY_FONT, 13, Color(0.78, 0.86, 0.94)))
	for i in 3:
		_hazard_titles.append(_bind("HazardTitle%d" % i, DISPLAY_FONT, 13, GOLD))
		_hazard_notes.append(_bind("HazardNote%d" % i, BODY_FONT, 12, Color(0.75, 0.82, 0.9)))


func show_card(card: StageDossier, layout: Dictionary, tab: int) -> void:
	_layout = layout
	var copy: Dictionary = card.presented()
	if card.selectable:
		_fill(_tag, card.tagline, "brief_tag", 16)
		_fill(_body, card.briefing, "brief_body", 15)
		_fill_boss(card)
		_fill_recon(card)
	else:
		_fill(_tag, String(copy["tagline"]), "brief_tag", 16)
		_fill(_body, String(copy["briefing"]), "brief_body", 15)
		_fill_redacted()
	apply_tab(tab)


func apply_tab(tab: int) -> void:
	var brief := tab == 0
	var recon := tab == 1
	var boss := tab == 2
	_tag.visible = brief
	_body.visible = brief
	for label in _recon_names:
		label.visible = recon and label.text != ""
	for label in _recon_notes:
		label.visible = recon and label.text != ""
	for label in _hazard_titles:
		label.visible = recon and label.text != ""
	for label in _hazard_notes:
		label.visible = recon and label.text != ""
	_boss_name.visible = boss and _boss_name.text != ""
	_boss_line.visible = boss and _boss_line.text != ""
	_weak.visible = boss and _weak.text != ""


func _fill_boss(card: StageDossier) -> void:
	var copy := _rect("boss_copy")
	var name_r := Rect2(copy.position, Vector2(copy.size.x, copy.size.y * 0.16))
	var line_r := Rect2(copy.position + Vector2(0, copy.size.y * 0.16), Vector2(copy.size.x, copy.size.y * 0.22))
	var weak_r := Rect2(copy.position + Vector2(0, copy.size.y * 0.74), Vector2(copy.size.x, copy.size.y * 0.26))
	_place_text(_boss_name, card.boss_name, name_r, 22)
	_place_text(_boss_line, card.boss_line, line_r, 14)
	_place_text(_weak, "WEAK POINT   " + card.weak_point, weak_r, 14)


func _fill_recon(card: StageDossier) -> void:
	var rows: Array = _layout.get("recon_rows", [])
	for i in _recon_names.size():
		if i >= rows.size():
			break
		var row: Rect2 = rows[i]
		var text := _text_beside(row, row.size.y)
		var name_r := Rect2(text.position, Vector2(text.size.x, text.size.y * 0.42))
		var note_r := Rect2(text.position + Vector2(0, text.size.y * 0.42), Vector2(text.size.x, text.size.y * 0.58))
		if i < card.recon.size():
			_place_text(_recon_names[i], card.recon[i].title, name_r, 14)
			_place_text(_recon_notes[i], card.recon[i].note, note_r, 13)
		else:
			_recon_names[i].text = ""
			_recon_notes[i].text = ""
	var hazards: Array = _layout.get("hazard_rows", [])
	for i in _hazard_titles.size():
		if i >= hazards.size():
			break
		var row: Rect2 = hazards[i]
		var text := _text_beside(row, minf(row.size.y, 36.0))
		var title_r := Rect2(text.position, Vector2(minf(180.0, text.size.x * 0.34), text.size.y))
		var note_r := Rect2(title_r.end.x + 8.0, text.position.y, maxf(20.0, text.end.x - title_r.end.x - 8.0), text.size.y)
		if i < card.hazard_notes.size():
			_place_text(_hazard_titles[i], card.hazard_notes[i].title, title_r, 13)
			_place_text(_hazard_notes[i], card.hazard_notes[i].note, note_r, 12)
		else:
			_hazard_titles[i].text = ""
			_hazard_notes[i].text = ""


func _fill_redacted() -> void:
	var rows: Array = _layout.get("recon_rows", [])
	for i in _recon_names.size():
		if i >= rows.size():
			break
		var row: Rect2 = rows[i]
		var text := _text_beside(row, row.size.y)
		_place_text(_recon_names[i], "REDACTED", Rect2(text.position, Vector2(text.size.x, text.size.y)), 14)
		_recon_notes[i].text = ""
	var hazards: Array = _layout.get("hazard_rows", [])
	for i in _hazard_titles.size():
		if i >= hazards.size():
			break
		var row: Rect2 = hazards[i]
		var text := _text_beside(row, minf(row.size.y, 36.0))
		_place_text(_hazard_titles[i], "REDACTED", text, 13)
		_hazard_notes[i].text = ""
	var copy := _rect("boss_copy")
	_boss_line.text = ""
	_place_text(_boss_name, "BOSS   ???", Rect2(copy.position, Vector2(copy.size.x, copy.size.y * 0.2)), 22)
	_place_text(_weak, "???", Rect2(copy.position + Vector2(0, copy.size.y * 0.7), Vector2(copy.size.x, copy.size.y * 0.25)), 14)


func _text_beside(row: Rect2, icon: float) -> Rect2:
	var x := row.position.x + icon + 8.0
	return Rect2(x, row.position.y, maxf(20.0, row.end.x - x), row.size.y)


func _bind(node_name: String, font: Font, font_px: int, color: Color) -> Label:
	var label := Label.new()
	label.name = node_name
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.clip_text = true
	label.add_theme_constant_override("line_spacing", 0)
	label.add_theme_font_override("font", font)
	label.add_theme_font_size_override("font_size", font_px)
	label.add_theme_color_override("font_color", color)
	add_child(label)
	return label


func _fill(label: Label, text: String, key: String, max_px: int) -> void:
	_place_text(label, text, _rect(key), max_px)


func _place_text(label: Label, text: String, rect: Rect2, max_px: int) -> void:
	label.text = ""
	label.add_theme_font_size_override("font_size", max_px)
	label.position = rect.position
	label.size = rect.size
	label.text = text
	_fit_label(label, max_px, rect.size)
	label.position = rect.position
	label.size = rect.size


func _rect(key: String) -> Rect2:
	return _layout.get(key, Rect2()) as Rect2


func _fit_label(label: Label, max_px: int, box: Vector2) -> void:
	var width := box.x
	var limit := box.y
	if width < 8.0:
		return
	var font := label.get_theme_font("font")
	var px := max_px
	while px > 10:
		label.add_theme_font_size_override("font_size", px)
		var measured := font.get_multiline_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, width, px)
		if measured.y <= limit + 1.0 and label.get_minimum_size().y <= limit + 1.0:
			return
		px -= 1
	label.add_theme_font_size_override("font_size", px)
