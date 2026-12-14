class_name TutorialBanner
extends Control
## Training cues, drawn over the playfield without a text card: a control
## chip and a short verb that float by the ship, a pulsing ring on the real
## thing to act on (drone, capsule, orb, shot) or a bracket on its power-bar
## box, and a thin progress strip. The root ignores the mouse so the ship
## still flies. Tab keys (stage drill) and the swap key (practice swap without
## the dual loadout) are consumed while `listen` asks for them.

signal tab_pressed(direction: int)
signal swap_pressed

const DISPLAY_FONT := preload("res://assets/fonts/Bungee-Regular.ttf")
const BODY_FONT := preload("res://assets/fonts/ChakraPetch-SemiBold.ttf")
const CYAN := Color(0.45, 1.0, 1.05)
const GOLD := Color(1.0, 0.82, 0.24)
const INK := Color(0.9, 0.94, 0.98)
const GREEN := Color(0.45, 1.0, 0.55)
const SHADE := Color(0.03, 0.02, 0.08, 0.82)
const CARD_H := 168.0
## Leaves the power bar (hud layout y=662) clear at 1280x720.
const BAR_CLEAR := 78.0
## The typing overlay owns y 0-96 and the bottom 96 px at 720.
const TYPING_TOP := 96.0
const TYPING_BOTTOM := 96.0
const COMPACT_H := 92.0
const STRIP_H := 22.0
const CUE_LIFT := 52.0
const CUE_FS := 18
const CHIP_FS := 16
const RING_R := 30.0
const PASS_S := 0.6

var listen := ""
## Typing owns the bottom bar, so the strip moves under the top bar.
var typing := false
## World node that owns the positions in `cue` (GameWorld), and the ship.
var world: Node2D
var ship: Node2D
## Hud, for the power-bar geometry a slot cue brackets.
var hud: Hud
var cue: Dictionary = {}
var message := ""
var message_sub := ""
var _number := 0
var _total := 0
var _passed := 0
var _pass_t := 0.0
var _time := 0.0
var _cue_style := _pill(SHADE, Color(CYAN, 0.55))
var _chip_style := _pill(Color(INK, 0.95), Color(INK, 1.0), 5)
var _message_style := _pill(SHADE, Color(GOLD, 0.7))


## The training band reserved above the power bar. Only the thin progress
## strip at its foot is drawn; WeaveBarLayout stacks above it.
static func card_rect(view: Vector2, compact: bool = false) -> Rect2:
	var width := minf(920.0, maxf(280.0, view.x - 64.0))
	if compact:
		var top := TYPING_TOP * view.y / 720.0 + 8.0
		var bottom_limit := view.y - TYPING_BOTTOM * view.y / 720.0 - 8.0
		var h := minf(COMPACT_H, maxf(48.0, bottom_limit - top))
		return Rect2((view.x - width) * 0.5, top, width, h)
	var clear := BAR_CLEAR if view.y >= 700.0 else 16.0
	var bottom := view.y - clear
	var height := CARD_H if view.y >= 640.0 else maxf(120.0, view.y * 0.26)
	var y := bottom - height
	if y < 8.0:
		y = 8.0
		height = maxf(80.0, bottom - y)
	return Rect2((view.x - width) * 0.5, y, width, height)


## The progress strip: the foot of the band, or under the top typing bar.
static func strip_rect(view: Vector2, compact: bool = false) -> Rect2:
	var band := card_rect(view, compact)
	var w := minf(420.0, band.size.x)
	var y := band.position.y if compact else band.end.y - STRIP_H
	return Rect2((view.x - w) * 0.5, y, w, STRIP_H)


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func show_step(number: int, total: int, passed: int) -> void:
	visible = true
	message = ""
	_number = number
	_total = total
	_passed = passed
	queue_redraw()


func show_message(title: String, sub: String) -> void:
	listen = ""
	cue = {}
	message = title
	message_sub = sub
	queue_redraw()


func set_typing(on: bool) -> void:
	typing = on


## A short green tick by the cue when a lesson passes. Never blocks input.
func flash_pass() -> void:
	_pass_t = PASS_S
	_passed += 1


func _process(delta: float) -> void:
	_time += delta
	_pass_t = maxf(0.0, _pass_t - delta)
	queue_redraw()


func _draw() -> void:
	var view := size if size.x > 1.0 else Vector2(1280, 720)
	_draw_strip(view)
	if message != "":
		_draw_message(view)
		return
	var ship_at := _screen(ship.position) if ship != null and is_instance_valid(ship) else view * 0.5
	var target: Vector2 = cue.get("target", Vector2.INF)
	if target != Vector2.INF:
		_draw_ring(_screen(target))
	var slot := int(cue.get("slot_index", -1))
	if slot >= 0:
		_draw_slot_bracket(slot, int(cue.get("slot_count", 0)))
	_draw_cue(view, ship_at)


func _draw_cue(view: Vector2, ship_at: Vector2) -> void:
	var verb := String(cue.get("verb", ""))
	var chip := String(cue.get("chip", ""))
	if verb == "" and chip == "":
		return
	var hold := bool(cue.get("hold", false))
	var chip_text := ("HOLD " if hold else "") + chip
	var chip_w := 0.0 if chip == "" else BODY_FONT.get_string_size(chip_text, HORIZONTAL_ALIGNMENT_LEFT, -1, CHIP_FS).x + 16.0
	var verb_w := DISPLAY_FONT.get_string_size(verb, HORIZONTAL_ALIGNMENT_LEFT, -1, CUE_FS).x
	var gap := 8.0 if chip != "" else 0.0
	var w := chip_w + gap + verb_w + 20.0
	var h := 32.0
	var top := TYPING_TOP * view.y / 720.0 + 6.0
	var bottom := view.y - (TYPING_BOTTOM * view.y / 720.0 if typing else BAR_CLEAR) - h - 30.0
	var y := ship_at.y - CUE_LIFT - h * 0.5
	if y < top:
		y = ship_at.y + CUE_LIFT - h * 0.5
	y = clampf(y, top, bottom)
	var x := clampf(ship_at.x - w * 0.5, 8.0, view.x - w - 8.0)
	var box := Rect2(x, y, w, h)
	draw_style_box(_cue_style, box)
	var cx := x + 10.0
	if chip != "":
		var chip_box := Rect2(cx, y + 4.0, chip_w, h - 8.0)
		draw_style_box(_chip_style, chip_box)
		draw_string(BODY_FONT, Vector2(cx + 8.0, y + h * 0.5 + 6.0), chip_text, HORIZONTAL_ALIGNMENT_LEFT, -1, CHIP_FS, Color(0.05, 0.04, 0.1))
		cx += chip_w + gap
	draw_string(DISPLAY_FONT, Vector2(cx, y + h * 0.5 + 7.0), verb, HORIZONTAL_ALIGNMENT_LEFT, -1, CUE_FS, CYAN)
	if _pass_t > 0.0:
		var a := clampf(_pass_t / PASS_S * 1.6, 0.0, 1.0)
		var pop := 1.0 + (1.0 - _pass_t / PASS_S) * 0.4
		draw_string(DISPLAY_FONT, Vector2(box.end.x + 8.0, y + h * 0.5 + 9.0), "✓", HORIZONTAL_ALIGNMENT_LEFT, -1, int(24 * pop), Color(GREEN, a))


func _draw_ring(at: Vector2) -> void:
	var pulse := 0.5 + 0.5 * sin(_time * 7.0)
	var r := RING_R + 4.0 * pulse
	draw_arc(at, r, 0.0, TAU, 40, Color(GOLD, 0.55 + 0.4 * pulse), 2.5, true)
	for i in 4:
		var dir := Vector2.from_angle(PI * 0.25 + float(i) * PI * 0.5)
		draw_line(at + dir * (r + 4.0), at + dir * (r + 12.0), Color(GOLD, 0.9), 2.5, true)


func _draw_slot_bracket(slot: int, count: int) -> void:
	var r := _slot_rect(slot, count)
	if r.size == Vector2.ZERO:
		return
	var pulse := 0.5 + 0.5 * sin(_time * 7.0)
	var box := r.grow(4.0 + 2.0 * pulse)
	var c := Color(GOLD, 0.6 + 0.4 * pulse)
	var arm := 10.0
	for corner in [box.position, Vector2(box.end.x, box.position.y), box.end, Vector2(box.position.x, box.end.y)]:
		var p: Vector2 = corner
		var sx := 1.0 if p.x == box.position.x else -1.0
		var sy := 1.0 if p.y == box.position.y else -1.0
		draw_line(p, p + Vector2(arm * sx, 0), c, 3.0)
		draw_line(p, p + Vector2(0, arm * sy), c, 3.0)
	var tip := Vector2(box.get_center().x, box.position.y - 6.0 - 4.0 * pulse)
	draw_colored_polygon(PackedVector2Array([tip, tip + Vector2(-9, -12), tip + Vector2(9, -12)]), c)


func _draw_strip(view: Vector2) -> void:
	if _total <= 0:
		return
	var strip := strip_rect(view, typing)
	var label := "TRAINING %d/%d" % [_number, _total] if message == "" else "TRAINING"
	draw_string(BODY_FONT, Vector2(strip.position.x, strip.position.y + 15.0), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(GOLD, 0.9))
	var pips := Rect2(strip.position.x + 116.0, strip.position.y + 7.0, strip.size.x - 116.0 - 64.0, 6.0)
	var gap := 3.0
	var w := minf(22.0, (pips.size.x - gap * float(_total - 1)) / float(_total))
	for i in _total:
		var color := GOLD if i < _passed else (CYAN if i + 1 == _number and message == "" else Color(INK, 0.22))
		draw_rect(Rect2(pips.position + Vector2(float(i) * (w + gap), 0), Vector2(w, 6)), color)
	var pause := "%s menu" % InputGlyphs.chip("pause")
	draw_string(BODY_FONT, Vector2(strip.end.x - 60.0, strip.position.y + 15.0), pause, HORIZONTAL_ALIGNMENT_LEFT, 60, 12, Color(INK, 0.55))


func _draw_message(view: Vector2) -> void:
	var w := maxf(DISPLAY_FONT.get_string_size(message, HORIZONTAL_ALIGNMENT_LEFT, -1, 26).x,
		BODY_FONT.get_string_size(message_sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x) + 40.0
	var box := Rect2((view.x - w) * 0.5, view.y * 0.3, w, 70.0)
	draw_style_box(_message_style, box)
	draw_string(DISPLAY_FONT, Vector2(box.position.x, box.position.y + 34.0), message, HORIZONTAL_ALIGNMENT_CENTER, w, 26, GOLD)
	draw_string(BODY_FONT, Vector2(box.position.x, box.position.y + 58.0), message_sub, HORIZONTAL_ALIGNMENT_CENTER, w, 15, INK)


func _slot_rect(slot: int, count: int) -> Rect2:
	if slot < 0 or slot >= count:
		return Rect2()
	var bar := hud.layout.power_bar_rect if hud != null and is_instance_valid(hud) else HudLayoutDef.new().power_bar_rect
	var rects := HudSlots.outer_rects(bar, count, false)
	return rects[slot] if slot < rects.size() else Rect2()


func _screen(local: Vector2) -> Vector2:
	if world == null or not is_instance_valid(world):
		return local
	return world.get_global_transform_with_canvas() * local


static func _pill(fill: Color, border: Color, radius: int = 16) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = border
	style.set_border_width_all(2)
	style.set_corner_radius_all(radius)
	return style


func _input(event: InputEvent) -> void:
	InputGlyphs.note_event(event)
	if not visible or listen == "":
		return
	if listen == "swap":
		var echo := event is InputEventKey and (event as InputEventKey).echo
		if InputMap.has_action("weapon_swap") and event.is_action_pressed("weapon_swap") and not echo:
			swap_pressed.emit()
			get_viewport().set_input_as_handled()
		return
	var key: InputEventKey = event as InputEventKey
	var joy: InputEventJoypadButton = event as InputEventJoypadButton
	if key != null:
		if not key.pressed or key.echo:
			return
		if key.keycode == KEY_Q or key.physical_keycode == KEY_Q:
			tab_pressed.emit(-1)
			get_viewport().set_input_as_handled()
		elif key.keycode == KEY_E or key.physical_keycode == KEY_E:
			tab_pressed.emit(1)
			get_viewport().set_input_as_handled()
	elif joy != null and joy.pressed:
		if joy.button_index == JOY_BUTTON_LEFT_SHOULDER:
			tab_pressed.emit(-1)
			get_viewport().set_input_as_handled()
		elif joy.button_index == JOY_BUTTON_RIGHT_SHOULDER:
			tab_pressed.emit(1)
			get_viewport().set_input_as_handled()
