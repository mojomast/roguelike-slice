class_name DraftPicker
extends Control
## Between-sector "pick 1 of 3 rule-benders" screen. Click a card or press
## 1/2/3. Animates the pick for any chooser (mouse, keys or --autoplay).

const DISPLAY_FONT := preload("res://assets/fonts/Bungee-Regular.ttf")
const CARD_SIZE := Vector2(300, 380)

@onready var cards_box: HBoxContainer = %Cards
@onready var title: Label = %Title

var _offer: Array = []
var _cards: Array[Button] = []
var _locked := false


func _ready() -> void:
	visible = false
	EventBus.upgrades_offered.connect(_on_offered)
	EventBus.upgrade_chosen.connect(_on_chosen)
	EventBus.state_changed.connect(func(s: String) -> void:
		if s in ["title", "ended"]:
			visible = false)


func _on_offered(options: Array) -> void:
	_offer = options
	_locked = false
	for c in cards_box.get_children():
		c.queue_free()
	_cards.clear()
	visible = true
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.2)
	title.pivot_offset = title.size * 0.5
	create_tween().tween_property(title, "scale", Vector2.ONE, 0.4).from(Vector2(0.6, 0.6)) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	for i in options.size():
		var card := _make_card(options[i], i)
		cards_box.add_child(card)
		_cards.append(card)
		card.modulate.a = 0.0
		var tw := card.create_tween().set_parallel(true)
		tw.tween_property(card, "modulate:a", 1.0, 0.25).set_delay(0.12 + i * 0.09)
		tw.tween_property(card, "scale", Vector2.ONE, 0.45).from(Vector2(0.7, 0.7)).set_delay(0.12 + i * 0.09) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func choose(index: int) -> void:
	if _locked or index < 0 or index >= _offer.size():
		return
	EventBus.upgrade_chosen.emit(_offer[index].id)


func _on_chosen(id: StringName) -> void:
	if _locked or not visible:
		return
	_locked = true
	var index := -1
	for i in _offer.size():
		if _offer[i].id == id:
			index = i
	for i in _cards.size():
		var tw := _cards[i].create_tween().set_parallel(true)
		if i == index:
			tw.tween_property(_cards[i], "scale", Vector2(1.15, 1.15), 0.15)
		else:
			tw.tween_property(_cards[i], "modulate:a", 0.0, 0.15)
	var out := create_tween()
	out.tween_interval(0.25)
	out.tween_property(self, "modulate:a", 0.0, 0.15)
	out.tween_callback(func() -> void: visible = false)


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	for i in 3:
		if event.is_action_pressed("pick_%d" % (i + 1)):
			choose(i)
			get_viewport().set_input_as_handled()


func _make_card(def: UpgradeDef, index: int) -> Button:
	var card := Button.new()
	card.custom_minimum_size = CARD_SIZE
	card.pivot_offset = CARD_SIZE * 0.5
	card.focus_mode = Control.FOCUS_NONE
	for state in ["normal", "hover", "pressed", "focus"]:
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.06, 0.07, 0.14, 0.97) if state == "normal" else Color(0.1, 0.12, 0.22, 1)
		sb.border_color = def.color if state != "normal" else Color(def.color, 0.6)
		sb.set_border_width_all(3 if state == "normal" else 5)
		sb.set_corner_radius_all(16)
		sb.shadow_color = Color(def.color, 0.25 if state != "normal" else 0.1)
		sb.shadow_size = 18
		card.add_theme_stylebox_override(state, sb)
	card.pressed.connect(choose.bind(index))
	card.mouse_entered.connect(func() -> void:
		if not _locked:
			card.create_tween().tween_property(card, "scale", Vector2(1.06, 1.06), 0.12))
	card.mouse_exited.connect(func() -> void:
		if not _locked:
			card.create_tween().tween_property(card, "scale", Vector2.ONE, 0.12))

	var box := VBoxContainer.new()
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	box.offset_left = 20
	box.offset_right = -20
	box.offset_top = 16
	box.offset_bottom = -16
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_theme_constant_override("separation", 8)
	card.add_child(box)

	box.add_child(_label("[%d]" % (index + 1), 16, Palette.TEXT_DIM))
	var glyph := _label(def.glyph, 60, def.color)
	glyph.add_theme_font_override("font", DISPLAY_FONT)
	box.add_child(glyph)
	box.add_child(_label(def.display_name, 27, Palette.TEXT))
	var tag := def.rarity_name().to_upper()
	if "weapon" in def.tags:
		tag += "  ·  WEAPON"
	box.add_child(_label(tag, 15, def.color))
	var desc := _label(def.description, 19, Palette.TEXT_DIM)
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(desc)
	return card


func _label(text: String, size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l
