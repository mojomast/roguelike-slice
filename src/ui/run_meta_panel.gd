class_name RunMetaPanel
extends Control
## Between-sector shop and boon prompt, built in code. RunController owns it.
## A scrap readout stays up during the sector; the cards only appear on a prompt.

signal picked(index: int)
signal continued
signal rerolled

const DISPLAY_FONT := preload("res://assets/fonts/Bungee-Regular.ttf")

## Shop card body sizing. The description wraps to the card width; long text
## drops to the minimum readable size and clips rather than spilling out.
const SHOP_DESC_PX := 15
const SHOP_DESC_MIN_PX := 13
const SHOP_DESC_WRAP_CHARS := 110
## Minimum width of a card body label (card is 280 wide minus 14 px padding each side).
const CARD_COPY_MIN_W := 200.0
## Blank line between the description and the price line.
const SHOP_BLURB_GAP := "\n\n"
const SHOP_BLURB_FALLBACK := "A new rule-bender for your ship."
## Wallet position during normal play: top-left, under the sector/score row.
const WALLET_PLAY_POS := Vector2(24, 108)
## While a prompt is open the wallet sits in the gap between the sector block
## (ends x 290) and the score (starts x 840), above the prompt title (y 70),
## so it covers neither the sector line nor the shop heading.
const WALLET_PROMPT_POS := Vector2(328, 8)
const WALLET_PROMPT_SIZE := Vector2(490, 22)
const WALLET_PROMPT_FONT := 15
## The card column ends above the power bar (top y 650 in the 720-tall view).
const COLUMN_BOTTOM_MARGIN := 88.0

var prompt_open := false

var _wallet: Label
var _dim: ColorRect
var _title: Label
var _body: Label
var _cards: HBoxContainer
var _reroll: Button
var _continue: Button
var _which := ""


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_wallet = Label.new()
	_wallet.position = WALLET_PLAY_POS
	_wallet.add_theme_font_override("font", DISPLAY_FONT)
	_wallet.add_theme_font_size_override("font_size", 18)
	_wallet.add_theme_color_override("font_color", Palette.GOLD)
	_wallet.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_wallet.visible = false
	add_child(_wallet)
	EventBus.typing_segment_started.connect(func(_id: StringName) -> void: _wallet.modulate.a = 0)
	EventBus.typing_segment_ended.connect(func(_id: StringName, _stats: Dictionary) -> void: _wallet.modulate.a = 1)
	EventBus.run_started.connect(func(_seed: int) -> void: _wallet.modulate.a = 1)
	_dim = ColorRect.new()
	_dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_dim.color = Color(0.02, 0.03, 0.07, 0.82)
	_dim.visible = false
	_dim.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_dim)
	var column := VBoxContainer.new()
	column.set_anchors_preset(Control.PRESET_FULL_RECT)
	column.offset_left = 80
	column.offset_right = -80
	column.offset_top = 70
	column.offset_bottom = -COLUMN_BOTTOM_MARGIN
	column.add_theme_constant_override("separation", 12)
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dim.add_child(column)
	_title = _label(28, Palette.PLAYER)
	_body = _label(16, Palette.TEXT)
	_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(_title)
	column.add_child(_body)
	_cards = HBoxContainer.new()
	_cards.alignment = BoxContainer.ALIGNMENT_CENTER
	_cards.add_theme_constant_override("separation", 18)
	_cards.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(_cards)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 16)
	column.add_child(row)
	_reroll = _button("REROLL")
	_continue = _button("CONTINUE")
	_reroll.pressed.connect(func() -> void: rerolled.emit())
	_continue.pressed.connect(func() -> void: continued.emit())
	row.add_child(_reroll)
	row.add_child(_continue)


func show_wallet(meta: RunMeta) -> void:
	if _wallet == null or meta == null:
		return
	_wallet.text = meta.wallet_text()
	_wallet.visible = true


func hide_wallet() -> void:
	if _wallet != null:
		_wallet.visible = false


func show_prompt(meta: RunMeta, which: String) -> void:
	_which = which
	prompt_open = true
	_place_wallet(true)
	_dim.visible = true
	show_wallet(meta)
	refresh(meta)
	EventBus.prompt_open_changed.emit(true)


func close_prompt() -> void:
	prompt_open = false
	_which = ""
	_place_wallet(false)
	if _dim != null:
		_dim.visible = false
	EventBus.prompt_open_changed.emit(false)


func _place_wallet(prompt: bool) -> void:
	if _wallet == null:
		return
	if prompt:
		_wallet.position = WALLET_PROMPT_POS
		_wallet.size = WALLET_PROMPT_SIZE
		_wallet.custom_minimum_size = WALLET_PROMPT_SIZE
		_wallet.clip_text = true
		_wallet.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		_wallet.add_theme_font_size_override("font_size", WALLET_PROMPT_FONT)
	else:
		_wallet.position = WALLET_PLAY_POS
		_wallet.clip_text = false
		_wallet.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
		_wallet.custom_minimum_size = Vector2.ZERO
		_wallet.add_theme_font_size_override("font_size", 18)


func refresh(meta: RunMeta) -> void:
	if meta == null or not prompt_open:
		return
	show_wallet(meta)
	for child in _cards.get_children():
		child.queue_free()
	if _which == "shop":
		_title.text = "SCRAP SHOP"
		var reroll_cost := meta.shop_inv.reroll_cost() if meta.shop_inv != null else meta.scrap.reroll_cost()
		_body.text = "Buy one card or fly on. Enter continues. 1-3 buys. R rerolls (%d scrap)." % reroll_cost
		for i in meta.stock.size():
			var def := meta.stock[i]
			var can_afford := meta.scrap.can_buy(meta.prices[i])
			var blurb := shop_card_blurb(def, meta.prices[i], can_afford)
			_cards.add_child(_card(i, def.display_name, def.rarity_name(),
				blurb, def.color, true))
	else:
		_title.text = "BOON"
		var floor := meta.boons.floor_rarity() if meta.boons != null else ""
		_body.text = "Pick a boon. Enter skips for scrap."
		if floor != "":
			_body.text += " One card is %s or better." % floor
		if meta.boons != null and meta.boons.is_locked():
			var chosen := BoonOffer.boon_id(meta.boons.picked())
			_body.text = "Locked in: %s. Enter to launch." % meta.display_name(chosen)
		elif meta.boons != null:
			var offer := meta.boons.current_offer()
			for i in offer.size():
				var boon: Dictionary = offer[i]
				var id := BoonOffer.boon_id(boon)
				_cards.add_child(_card(i, meta.display_name(id), BoonOffer.boon_rarity(boon),
					meta.boon_blurb(id), Palette.PLAYER))
	_reroll.disabled = meta.boons != null and meta.boons.is_locked() and _which != "shop"


func _unhandled_input(event: InputEvent) -> void:
	if not prompt_open or not (event is InputEventKey):
		return
	var key := event as InputEventKey
	if not key.pressed or key.echo:
		return
	var index := -1
	match key.physical_keycode:
		KEY_1, KEY_KP_1:
			index = 0
		KEY_2, KEY_KP_2:
			index = 1
		KEY_3, KEY_KP_3:
			index = 2
		KEY_R:
			rerolled.emit()
			get_viewport().set_input_as_handled()
			return
		KEY_ENTER, KEY_KP_ENTER:
			continued.emit()
			get_viewport().set_input_as_handled()
			return
	if index >= 0:
		picked.emit(index)
		get_viewport().set_input_as_handled()


## Card body for a shop entry: the upgrade's description (or an effects summary
## when the text is missing), a blank line, then the unchanged price line.
static func shop_card_blurb(def: UpgradeDef, price: int, can_afford: bool) -> String:
	var desc := ""
	if def != null:
		desc = def.description.strip_edges()
		if desc == "":
			desc = _effects_summary(def.effects)
	if desc == "":
		desc = SHOP_BLURB_FALLBACK
	var afford := "BUY" if can_afford else "SHORT"
	return "%s%s%d scrap  ·  %s" % [desc, SHOP_BLURB_GAP, price, afford]


## Readable fallback built only from the shipped effect keys.
static func _effects_summary(effects: Dictionary) -> String:
	var parts := PackedStringArray()
	for key in effects.keys():
		var label := String(key).capitalize().strip_edges()
		if label != "":
			parts.append(label)
	if parts.is_empty():
		return ""
	return "Changes: %s." % ", ".join(parts)


func _card(index: int, title: String, rarity: String, blurb: String, color: Color,
		dense: bool = false) -> Button:
	var card := Button.new()
	card.custom_minimum_size = Vector2(280, 220)
	card.focus_mode = Control.FOCUS_NONE
	card.pressed.connect(func() -> void: picked.emit(index))
	for state in ["normal", "hover", "pressed", "focus"]:
		var box := StyleBoxFlat.new()
		box.bg_color = Color(0.06, 0.07, 0.12, 0.96)
		box.border_color = color
		box.set_border_width_all(3)
		box.set_corner_radius_all(12)
		card.add_theme_stylebox_override(state, box)
	var column := VBoxContainer.new()
	column.set_anchors_preset(Control.PRESET_FULL_RECT)
	column.offset_left = 14
	column.offset_right = -14
	column.offset_top = 12
	column.offset_bottom = -12
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(column)
	var head := _label(20, color)
	head.text = "[%d]  %s" % [index + 1, title.to_upper()]
	column.add_child(head)
	var mid := _label(14, Palette.GOLD)
	mid.text = rarity.to_upper()
	column.add_child(mid)
	var copy := _label(SHOP_DESC_PX, Palette.TEXT)
	copy.text = blurb
	copy.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	# Autowrap labels report no width of their own; without a minimum width and
	# vertical fill the body collapsed to nothing inside the card column.
	copy.size_flags_vertical = Control.SIZE_EXPAND_FILL
	copy.custom_minimum_size = Vector2(CARD_COPY_MIN_W, 0)
	if dense:
		copy.clip_text = true
		if blurb.length() > SHOP_DESC_WRAP_CHARS:
			copy.add_theme_font_size_override("font_size", SHOP_DESC_MIN_PX)
	column.add_child(copy)
	return card


func _label(size: int, color: Color) -> Label:
	var label := Label.new()
	label.add_theme_font_override("font", DISPLAY_FONT)
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


func _button(text: String) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(220, 48)
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_font_override("font", DISPLAY_FONT)
	button.add_theme_font_size_override("font_size", 16)
	return button
