class_name SectorMap
extends Control
## Between-draft branching route picker. Shows the seeded 3-column sector map
## and lets the player pick one of the two reachable routes by clicking a card
## or pressing 1 / 2. Instantiated by RunController when UI is present.

const DISPLAY_FONT := preload("res://assets/fonts/Bungee-Regular.ttf")
const CARD_SIZE := Vector2(340, 210)
const GRAPH_MARGIN_X := 90.0
const GRAPH_MARGIN_Y := 32.0
const NODE_RADIUS := 14.0
const ACTIVE_NODE_RADIUS := 18.0
const EDGE_WIDTH := 2.5
const ACTIVE_EDGE_WIDTH := 4.0

@onready var title: Label = %Title
@onready var map_graph: Control = %MapGraph
@onready var choices_box: HBoxContainer = %Choices

var _columns: Array = []
var _current_id: StringName = &""
var _visited_ids: Array[StringName] = []
var _offer: Array[RunState.RouteNode] = []
var _cards: Array[Button] = []
var _locked := false


func _ready() -> void:
	visible = false
	map_graph.draw.connect(_draw_map_graph)
	EventBus.route_offered.connect(_on_offered)
	EventBus.route_chosen.connect(_on_chosen)
	EventBus.state_changed.connect(func(s: String) -> void:
		if s in ["title", "ended", "playing"]:
			visible = false)


## Supplies the full 3-column map, current node id and visited path so the
## graph view can highlight progress and reachable branches.
func setup(columns: Array, current_id: StringName, visited_ids: Array) -> void:
	_columns = columns.duplicate(false)
	_current_id = current_id
	_visited_ids.clear()
	for id_any in visited_ids:
		_visited_ids.append(id_any as StringName)
	if is_inside_tree() and map_graph != null:
		map_graph.queue_redraw()


func current_offer() -> Array[RunState.RouteNode]:
	return _offer.duplicate()


func choose(index: int) -> void:
	if _locked or index < 0 or index >= _offer.size():
		return
	EventBus.route_chosen.emit(_offer[index].id)


func _on_offered(options: Array) -> void:
	_offer.clear()
	for opt in options:
		if opt is RunState.RouteNode:
			_offer.append(opt as RunState.RouteNode)
	_locked = false
	visible = true
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.18)
	title.pivot_offset = title.size * 0.5
	create_tween().tween_property(title, "scale", Vector2.ONE, 0.35).from(Vector2(0.7, 0.7)) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_rebuild_cards()
	map_graph.queue_redraw()
	for i in _cards.size():
		var card := _cards[i]
		card.modulate.a = 0.0
		var delay := 0.08 + i * 0.08
		var tw := card.create_tween().set_parallel(true)
		tw.tween_property(card, "modulate:a", 1.0, 0.22).set_delay(delay)
		tw.tween_property(card, "scale", Vector2.ONE, 0.38).from(Vector2(0.8, 0.8)).set_delay(delay) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _on_chosen(route_id: StringName) -> void:
	if _locked or not visible:
		return
	_locked = true
	var index := -1
	for i in _offer.size():
		if _offer[i].id == route_id:
			index = i
	for i in _cards.size():
		var tw := _cards[i].create_tween().set_parallel(true)
		if i == index:
			tw.tween_property(_cards[i], "scale", Vector2(1.08, 1.08), 0.14)
		else:
			tw.tween_property(_cards[i], "modulate:a", 0.0, 0.14)
	var out := create_tween()
	out.tween_interval(0.18)
	out.tween_property(self, "modulate:a", 0.0, 0.14)
	out.tween_callback(func() -> void: visible = false)


func _unhandled_input(event: InputEvent) -> void:
	if not visible or _locked:
		return
	var picked := -1
	for i in mini(2, _offer.size()):
		var action := "pick_%d" % (i + 1)
		if InputMap.has_action(action) and event.is_action_pressed(action):
			picked = i
	if picked < 0 and event is InputEventKey:
		var key_event := event as InputEventKey
		if key_event.pressed and not key_event.echo:
			match key_event.physical_keycode:
				KEY_1, KEY_KP_1:
					picked = 0
				KEY_2, KEY_KP_2:
					picked = 1
	if picked < 0 or picked >= _offer.size():
		return
	choose(picked)
	get_viewport().set_input_as_handled()


func _rebuild_cards() -> void:
	for c in choices_box.get_children():
		c.queue_free()
	_cards.clear()
	for i in _offer.size():
		var card := _make_route_card(_offer[i], i)
		choices_box.add_child(card)
		_cards.append(card)


func _make_route_card(node: RunState.RouteNode, index: int) -> Button:
	var card := Button.new()
	card.custom_minimum_size = CARD_SIZE
	card.pivot_offset = CARD_SIZE * 0.5
	card.focus_mode = Control.FOCUS_NONE
	card.scale = Vector2.ONE
	card.pressed.connect(choose.bind(index))
	card.mouse_entered.connect(func() -> void:
		if not _locked:
			card.create_tween().tween_property(card, "scale", Vector2(1.05, 1.05), 0.1))
	card.mouse_exited.connect(func() -> void:
		if not _locked:
			card.create_tween().tween_property(card, "scale", Vector2.ONE, 0.1))
	for st in ["normal", "hover", "pressed", "focus"]:
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.06, 0.07, 0.14, 0.96) if st == "normal" else Color(0.11, 0.13, 0.24, 1.0)
		sb.border_color = node.color if st != "normal" else Color(node.color, 0.65)
		sb.set_border_width_all(3 if st == "normal" else 5)
		sb.set_corner_radius_all(14)
		sb.shadow_color = Color(node.color, 0.24 if st != "normal" else 0.1)
		sb.shadow_size = 16
		card.add_theme_stylebox_override(st, sb)
	var box := VBoxContainer.new()
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	box.offset_left = 18
	box.offset_right = -18
	box.offset_top = 14
	box.offset_bottom = -14
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_theme_constant_override("separation", 6)
	card.add_child(box)

	box.add_child(_label("[%d]  SECTOR %d" % [index + 1, node.column + 1], 14, Palette.TEXT_DIM))
	var header := _label("%s  %s" % [node.glyph, node.display_name.to_upper()], 24, node.color)
	header.add_theme_font_override("font", DISPLAY_FONT)
	box.add_child(header)
	var desc := _label(node.description, 17, Palette.TEXT)
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(desc)
	var mod := ModifierDef.of_route(node)
	if mod != null:
		var tag := _label("◆ %s" % mod.display_name.to_upper(), 13, mod.color)
		box.add_child(tag)
		card.tooltip_text = "%s\n%s" % [mod.display_name, mod.description]
	var lvl := LevelLibrary.by_id(node.level_id) if node.level_id != &"" else null
	var lvl_name := lvl.display_name if lvl != null else String(node.level_id)
	var rank_text := "RANK +%d" % node.rank_delta if node.rank_delta > 0 else "RANK +0"
	box.add_child(_label("%s  ·  %s" % [lvl_name.to_upper(), rank_text], 13, Palette.TEXT_DIM))
	return card


func _draw_map_graph() -> void:
	if _columns.is_empty():
		return
	var sz := map_graph.size
	var cols := _columns.size()
	var positions := {}
	for c in cols:
		var col: Array = _columns[c]
		var t_x := float(c) / float(maxi(1, cols - 1))
		var x := lerpf(GRAPH_MARGIN_X, sz.x - GRAPH_MARGIN_X, t_x)
		var rows := col.size()
		for r in rows:
			var node: RunState.RouteNode = col[r]
			var t_y := 0.5 if rows <= 1 else float(r) / float(rows - 1)
			var y := lerpf(GRAPH_MARGIN_Y, sz.y - GRAPH_MARGIN_Y, t_y)
			positions[node.id] = Vector2(x, y)
	var offered_ids := {}
	for opt in _offer:
		offered_ids[opt.id] = true
	for col_any in _columns:
		var col: Array = col_any
		for node_any in col:
			var node: RunState.RouteNode = node_any
			var from_pos: Vector2 = positions[node.id]
			for next_id in node.next_ids:
				if not positions.has(next_id):
					continue
				var to_pos: Vector2 = positions[next_id]
				var is_option := node.id == _current_id and offered_ids.has(next_id)
				var is_traversed := _visited_ids.has(node.id) and _visited_ids.has(next_id)
				var line_col := Color(0.45, 0.92, 1.0, 0.92) if is_option else (
					Color(0.85, 0.9, 1.0, 0.75) if is_traversed else Color(0.35, 0.4, 0.55, 0.4))
				var width := ACTIVE_EDGE_WIDTH if is_option else EDGE_WIDTH
				map_graph.draw_line(from_pos, to_pos, line_col, width, true)
	for col_any in _columns:
		var col: Array = col_any
		for node_any in col:
			var node: RunState.RouteNode = node_any
			var pos: Vector2 = positions[node.id]
			var is_current := node.id == _current_id
			var is_offered := offered_ids.has(node.id)
			var is_visited := _visited_ids.has(node.id)
			var radius := ACTIVE_NODE_RADIUS if (is_current or is_offered) else NODE_RADIUS
			var fill := node.color if (is_offered or is_current) else (
				Color(node.color, 0.55) if is_visited else Color(0.18, 0.22, 0.34, 0.9))
			map_graph.draw_circle(pos, radius, fill)
			var rim := Palette.TEXT if (is_current or is_offered) else Color(node.color, 0.55)
			map_graph.draw_arc(pos, radius + 2.0, 0.0, TAU, 24, rim, 2.0, true)


func _label(text: String, size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l
