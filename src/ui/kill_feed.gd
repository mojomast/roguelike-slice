class_name KillFeed
extends Control
## Cosmetic on-screen kill feed. Owns one KillFeedModel and one
## KillStreakTracker, listens for EventBus.enemy_destroyed and draws up to
## MAX_ENTRIES right-aligned lines. The clock is the widget's own accumulated
## process delta, so the feed never touches gameplay state or RNG. It is
## input-transparent and disconnects on exit so freeing it leaves no signal
## behind.

const WIDTH := 280.0
const LINE_HEIGHT := 18.0
const FONT_SIZE := 13
## Right edge aligned with the HUD's right-hand readouts; below the
## lives/sector rows and the blood meter, clear of the power bar.
const RIGHT_MARGIN := 28.0
const TOP := 116.0
const MAX_ENTRIES := KillFeedModel.MAX_ENTRIES

## KillStreakTracker milestone ids mapped to the feed text they show.
const MILESTONE_LABELS := {
	&"streak_10": "STREAK x10",
	&"streak_25": "STREAK x25",
	&"streak_50": "STREAK x50",
	&"streak_100": "STREAK x100",
}
const STREAK_ENDED_FORMAT := "STREAK ENDED x%d"

var _model := KillFeedModel.new()
var _streak := KillStreakTracker.new()
var _clock := 0.0
var _active := false


func _init() -> void:
	custom_minimum_size = Vector2(WIDTH, LINE_HEIGHT * MAX_ENTRIES)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _ready() -> void:
	set_anchors_preset(Control.PRESET_TOP_RIGHT)
	offset_left = -WIDTH - RIGHT_MARGIN
	offset_right = -RIGHT_MARGIN
	offset_top = TOP
	offset_bottom = TOP + LINE_HEIGHT * MAX_ENTRIES
	if not EventBus.enemy_destroyed.is_connected(_on_enemy_destroyed):
		EventBus.enemy_destroyed.connect(_on_enemy_destroyed)
	if not _streak.streak_broken.is_connected(_on_streak_broken):
		_streak.streak_broken.connect(_on_streak_broken)


func _exit_tree() -> void:
	if EventBus.enemy_destroyed.is_connected(_on_enemy_destroyed):
		EventBus.enemy_destroyed.disconnect(_on_enemy_destroyed)


## Newest-first text lines, e.g. "DART" or "DART x3".
func line_texts() -> PackedStringArray:
	var out := PackedStringArray()
	for item in _model.entries(_clock):
		out.append(format_line(String(item["text_key"]), int(item["count"])))
	return out


func line_count() -> int:
	return _model.entries(_clock).size()


func clear() -> void:
	_model.clear()
	_active = false
	queue_redraw()


static func format_line(text: String, count: int) -> String:
	return text if count <= 1 else "%s x%d" % [text, count]


## Feed text for a KillStreakTracker milestone id, or "" for an unknown id.
static func milestone_text(id: StringName) -> String:
	return String(MILESTONE_LABELS.get(id, ""))


func _on_enemy_destroyed(enemy_id: StringName, _position: Vector2, _points: int) -> void:
	var text := String(enemy_id).to_upper()
	if text == "":
		return
	_push_line(text)
	var reached := _streak.on_kill(_clock)
	for id in reached:
		var label := milestone_text(id)
		if label != "":
			_push_line(label)


func _on_streak_broken(length: int) -> void:
	_push_line(STREAK_ENDED_FORMAT % length)


func _push_line(text: String) -> void:
	_model.push(_clock, text)
	_active = true
	queue_redraw()


func _process(delta: float) -> void:
	_clock += delta
	_streak.tick(_clock)
	if _active:
		if _model.entries(_clock).is_empty():
			_active = false
		queue_redraw()


func _draw() -> void:
	var font := ThemeDB.fallback_font
	var y := 0.0
	for item in _model.entries(_clock):
		var alpha := float(item["alpha"])
		var count := int(item["count"])
		var color := Palette.GOLD if count > 1 else Palette.TEXT
		var text := format_line(String(item["text_key"]), count)
		draw_string(font, Vector2(0.0, y + FONT_SIZE), text, HORIZONTAL_ALIGNMENT_RIGHT, size.x,
			FONT_SIZE, Color(color, alpha))
		y += LINE_HEIGHT
