class_name DraftPicker
extends Control
## Between-sector "pick 1 of 3 rule-benders" screen. Click a card or press
## 1/2/3. Animates the pick for any chooser (mouse, keys or --autoplay).
## Cards use the level art set's frames, icons and card back as named by the
## level's HudLayoutDef (the back is shown, then flipped over, on deal);
## without a frame a card is drawn as a styled box with the upgrade's glyph.
##
## Reroll, skip and banish are local intents. The picker updates its own offer
## when it has a registry/rng (see setup); RunController listens to the signals
## to advance the run and grant ships.

signal reroll_requested
signal skip_requested
signal banish_requested(index: int)

const DISPLAY_FONT := preload("res://assets/fonts/Bungee-Regular.ttf")
const CARD_SIZE := Vector2(300, 380)
const SHARDS_PER_SHIP := 3

@onready var cards_box: HBoxContainer = %Cards
@onready var title: Label = %Title
@onready var reroll_button: Button = %RerollButton
@onready var skip_button: Button = %SkipButton
@onready var banish_button: Button = %BanishButton

var shards := 0
## Which gun receives the card. 0 is slot A. Tab / L3 toggles it.
var target_slot := 0
var preview_rack: WeaponRack
## When the offer contains this id, the card reads as a legendary roll.
var legendary_id: StringName = &""
var _hint: Label

var _offer: Array = []
var _cards: Array[Button] = []
var _locked := false
var _reroll_used := false
var _skip_used := false
var _banish_mode := false
var _registry: UpgradeRegistry = null
var _rng: SeededRng = null
var _owned: Array = []


func _ready() -> void:
	visible = false
	_hint = get_node_or_null("VBox/Hint") as Label
	reroll_button.pressed.connect(_on_reroll_pressed)
	skip_button.pressed.connect(_on_skip_pressed)
	banish_button.pressed.connect(toggle_banish)
	EventBus.upgrades_offered.connect(_on_offered)
	EventBus.upgrade_chosen.connect(_on_chosen)
	EventBus.state_changed.connect(func(s: String) -> void:
		if s in ["title", "ended"]:
			visible = false
			shards = 0)


## Gives the picker the seeded data it needs to reroll and banish locally.
## Without it every action stays a safe no-op (except the intent signals).
func setup(registry: UpgradeRegistry, rng: SeededRng, owned: Array) -> void:
	_registry = registry
	_rng = rng
	_owned = owned


func current_offer() -> Array:
	return _offer.duplicate()


func is_banishing() -> bool:
	return _banish_mode


func shards_to_lives() -> int:
	return floori(float(shards) / float(SHARDS_PER_SHIP))


func _on_offered(options: Array) -> void:
	_offer = options.duplicate()
	_locked = false
	_reroll_used = false
	_skip_used = false
	_banish_mode = false
	visible = true
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.2)
	title.pivot_offset = title.size * 0.5
	create_tween().tween_property(title, "scale", Vector2.ONE, 0.4).from(Vector2(0.6, 0.6)) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_refresh_slot()
	_rebuild_cards()
	var ui := layout()
	var back := SkinLibrary.lookup(ui.card_back_key) if ui.card_back_key != "" else {}
	for i in _cards.size():
		var card := _cards[i]
		card.modulate.a = 0.0
		var delay := 0.12 + i * 0.09
		var tw := card.create_tween().set_parallel(true)
		tw.tween_property(card, "modulate:a", 1.0, 0.25).set_delay(delay)
		tw.tween_property(card, "scale", Vector2.ONE, 0.45).from(Vector2(0.7, 0.7)).set_delay(delay) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		if card.has_meta("frame") and not back.is_empty():
			_deal_face_down(card, back, delay + 0.45)
	_update_buttons()


## Shows the card back, then flips the card over to its face.
func _deal_face_down(card: Button, back: Dictionary, flip_at: float) -> void:
	var frame: TextureRect = card.get_meta("frame")
	var face := frame.texture
	frame.texture = back.texture
	var content: Control = card.get_meta("content")
	content.visible = false
	var tw := card.create_tween()
	tw.tween_interval(flip_at)
	tw.tween_property(card, "scale:x", 0.0, 0.09)
	tw.tween_callback(func() -> void:
		frame.texture = face
		content.visible = true)
	tw.tween_property(card, "scale:x", 1.0, 0.11)


func choose(index: int) -> void:
	if _locked or index < 0 or index >= _offer.size():
		return
	if preview_rack != null and not preview_rack.slots[target_slot].can_install(_offer[index]):
		return
	EventBus.upgrade_chosen.emit(_offer[index].id)


## Draws a fresh offer once per draft from the seeded rng. Cards in the current
## offer are skipped when the registry has enough alternatives.
func reroll() -> void:
	if _locked or _reroll_used or _registry == null or _rng == null:
		return
	_reroll_used = true
	var exclude: Array = []
	for def in _offer:
		exclude.append(def.id)
	var fresh := _registry.reroll_offer(_rng, _owned, _offer.size(), "", exclude)
	fresh = _shape_offer(fresh)
	if not fresh.is_empty():
		_offer = fresh
		_rebuild_cards()
	_update_buttons()
	reroll_requested.emit()


## Skips the draft and grants one life shard. Three shards make a ship.
func skip() -> void:
	if _locked or _skip_used or not visible:
		return
	_skip_used = true
	shards += 1
	_update_buttons()
	skip_requested.emit()


func toggle_banish() -> void:
	if _locked or _offer.is_empty():
		return
	_banish_mode = not _banish_mode
	_update_buttons()


## Banishes the card at `index` for the rest of the run and draws a replacement
## when possible so the draft keeps its size.
func banish(index: int) -> void:
	if _locked or index < 0 or index >= _offer.size():
		return
	_banish_mode = false
	var def: UpgradeDef = _offer[index]
	if _registry != null:
		_registry.banish(def.id)
	_offer.remove_at(index)
	if _registry != null and _rng != null and not _offer.is_empty():
		var exclude: Array = []
		for other in _offer:
			exclude.append(other.id)
		var replacement := _registry.reroll_offer(_rng, _owned, 1, "", exclude)
		if not replacement.is_empty():
			_offer.append(replacement[0])
	_rebuild_cards()
	_update_buttons()
	banish_requested.emit(index)


func _on_reroll_pressed() -> void:
	reroll()


## Asks the session balancer to drop cards the run just saw, or cards that
## share nothing with a build that already has a direction.
func _shape_offer(offer: Array) -> Array[UpgradeDef]:
	var unchanged: Array[UpgradeDef] = []
	for item in offer:
		if item is UpgradeDef:
			unchanged.append(item as UpgradeDef)
	if _registry == null or unchanged.is_empty():
		return unchanged
	var shell := MetaShell.find_from(self)
	if shell == null or shell.group == null:
		return unchanged
	var shaped: Array = shell.group.balance_offer(_registry, _owned, shell.group.next_salt(), unchanged)
	var out: Array[UpgradeDef] = []
	for item in shaped:
		if item is UpgradeDef:
			out.append(item as UpgradeDef)
	return out if not out.is_empty() else unchanged


func _on_skip_pressed() -> void:
	skip()


func _on_card_pressed(index: int) -> void:
	if _banish_mode:
		banish(index)
	else:
		choose(index)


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
	if not visible or _locked:
		return
	var key: Key = KEY_NONE
	if event is InputEventKey:
		var key_event := event as InputEventKey
		if key_event.pressed and not key_event.echo:
			key = key_event.physical_keycode
	var swap_echo := event is InputEventKey and (event as InputEventKey).echo
	if InputMap.has_action("weapon_swap") and event.is_action_pressed("weapon_swap") and not swap_echo:
		target_slot = 1 - target_slot
		_refresh_slot()
		_update_previews()
		get_viewport().set_input_as_handled()
		return
	if key == KEY_R:
		reroll()
		get_viewport().set_input_as_handled()
		return
	if key == KEY_S:
		skip()
		get_viewport().set_input_as_handled()
		return
	if key == KEY_B:
		toggle_banish()
		get_viewport().set_input_as_handled()
		return
	var picked := -1
	for i in 3:
		var action := "pick_%d" % (i + 1)
		if InputMap.has_action(action) and event.is_action_pressed(action):
			picked = i
	if picked < 0:
		match key:
			KEY_1, KEY_KP_1:
				picked = 0
			KEY_2, KEY_KP_2:
				picked = 1
			KEY_3, KEY_KP_3:
				picked = 2
	if picked < 0:
		return
	if _banish_mode:
		banish(picked)
	else:
		choose(picked)
	get_viewport().set_input_as_handled()


func _rebuild_cards() -> void:
	for c in cards_box.get_children():
		c.queue_free()
	_cards.clear()
	for i in _offer.size():
		var card := _make_card(_offer[i], i)
		cards_box.add_child(card)
		_cards.append(card)
	_update_previews()


func _update_previews() -> void:
	if preview_rack == null:
		return
	for i in _cards.size():
		var text := BuildShowcase.comparison(preview_rack.slots[target_slot], _offer[i])
		var desc := _cards[i].get_meta("description") as Label
		var def := _offer[i] as UpgradeDef
		_cards[i].disabled = not preview_rack.slots[target_slot].can_install(def)
		var full := def.description + ("\n" + text if not text.is_empty() else "")
		_cards[i].tooltip_text = full
		desc.text = full
		if _cards[i].has_meta("frame"):
			desc.max_lines_visible = 4
			desc.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS


func _update_buttons() -> void:
	if reroll_button != null:
		reroll_button.disabled = _locked or _reroll_used
	if skip_button != null:
		skip_button.disabled = _locked or _skip_used
	if banish_button != null:
		banish_button.disabled = _locked or _offer.is_empty()
		banish_button.text = "CANCEL BANISH (B)" if _banish_mode else "BANISH (B)"


## The active level's UI layout (card keys and regions).
static func layout() -> HudLayoutDef:
	var level := LevelLibrary.current()
	return level.hud if level != null and level.hud != null else HudLayoutDef.new()


## Frame key for an upgrade's rarity, e.g. card_common, card_uncommon, card_rare.
static func frame_key(def: UpgradeDef) -> String:
	return layout().card_frame_prefix + String(UpgradeDef.Rarity.keys()[def.rarity]).to_lower()


static func icon_key(def: UpgradeDef) -> String:
	return layout().upgrade_icon_prefix + String(def.id)


func _make_card(def: UpgradeDef, index: int) -> Button:
	var frame := SkinLibrary.lookup(frame_key(def))
	var card := Button.new()
	var card_size := CARD_SIZE if frame.is_empty() else layout().card_size
	card.custom_minimum_size = card_size
	card.pivot_offset = card_size * 0.5
	card.focus_mode = Control.FOCUS_NONE
	card.scale = Vector2.ONE
	card.pressed.connect(_on_card_pressed.bind(index))
	card.mouse_entered.connect(func() -> void:
		if not _locked:
			card.create_tween().tween_property(card, "scale", Vector2(1.06, 1.06), 0.12))
	card.mouse_exited.connect(func() -> void:
		if not _locked:
			card.create_tween().tween_property(card, "scale", Vector2.ONE, 0.12))
	if frame.is_empty():
		_build_box_card(card, def, index)
	else:
		_build_art_card(card, def, index, frame)
	return card


func _build_art_card(card: Button, def: UpgradeDef, index: int, frame: Dictionary) -> void:
	var ui := layout()
	for state in ["normal", "hover", "pressed", "focus"]:
		card.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	var tex := TextureRect.new()
	tex.texture = frame.texture
	tex.stretch_mode = TextureRect.STRETCH_SCALE
	tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(tex, Rect2(0, 0, 1, 1))
	card.add_child(tex)
	card.set_meta("frame", tex)
	var content := Control.new()
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(content, Rect2(0, 0, 1, 1))
	card.add_child(content)
	card.set_meta("content", content)

	var name_label := _label(def.display_name.to_upper(), 17, Palette.TEXT)
	name_label.add_theme_font_override("font", DISPLAY_FONT)
	name_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	name_label.clip_text = true
	_place(name_label, ui.card_title_area)
	content.add_child(name_label)
	var icon := SkinLibrary.lookup(icon_key(def))
	if icon.is_empty():
		var glyph := _label(def.glyph, 54, def.color)
		glyph.add_theme_font_override("font", DISPLAY_FONT)
		glyph.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_place(glyph, ui.card_icon_area)
		content.add_child(glyph)
	else:
		var icon_rect := TextureRect.new()
		icon_rect.texture = icon.texture
		icon_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_place(icon_rect, ui.card_icon_area)
		content.add_child(icon_rect)
	var desc := _label(def.description, 14, Palette.TEXT_DIM)
	card.set_meta("description", desc)
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_place(desc, ui.card_desc_area)
	content.add_child(desc)
	var tag := _label(_tag_text(def), 13, def.color)
	tag.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_place(tag, ui.card_tag_area)
	content.add_child(tag)
	var key := _label("[%d]" % (index + 1), 13, Palette.TEXT_DIM)
	_place(key, ui.card_index_area)
	content.add_child(key)


func _build_box_card(card: Button, def: UpgradeDef, index: int) -> void:
	for state in ["normal", "hover", "pressed", "focus"]:
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.06, 0.07, 0.14, 0.97) if state == "normal" else Color(0.1, 0.12, 0.22, 1)
		sb.border_color = def.color if state != "normal" else Color(def.color, 0.6)
		sb.set_border_width_all(3 if state == "normal" else 5)
		sb.set_corner_radius_all(16)
		sb.shadow_color = Color(def.color, 0.25 if state != "normal" else 0.1)
		sb.shadow_size = 18
		card.add_theme_stylebox_override(state, sb)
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
	box.add_child(_label(_tag_text(def), 15, def.color))
	var desc := _label(def.description, 19, Palette.TEXT_DIM)
	card.set_meta("description", desc)
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(desc)


func _refresh_slot() -> void:
	var name := "A" if target_slot == 0 else "B"
	if _hint != null:
		_hint.text = "Into slot %s  ·  1 / 2 / 3 picks  ·  Tab / L3 switches slot  ·  R reroll  ·  S skip  ·  B banish" % name


func _tag_text(def: UpgradeDef) -> String:
	if legendary_id != &"" and def.id == legendary_id:
		return "LEGENDARY"
	var tag := def.rarity_name().to_upper()
	if "weapon" in def.tags:
		tag += "  ·  WEAPON"
	return tag


## Anchors a control to a rect given as fractions of its parent.
func _place(c: Control, frac: Rect2) -> void:
	c.anchor_left = frac.position.x
	c.anchor_top = frac.position.y
	c.anchor_right = frac.end.x
	c.anchor_bottom = frac.end.y
	c.offset_left = 0
	c.offset_top = 0
	c.offset_right = 0
	c.offset_bottom = 0


func _label(text: String, size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l
