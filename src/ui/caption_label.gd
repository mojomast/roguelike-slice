class_name CaptionLabel
extends Control
## Accessibility subtitle widget. Owns one CaptionQueue and draws its current
## caption in a dark rounded plate, bottom-centre above the power bar.
##
## It only reacts while AccessibilityOptions.captions_on() is true, so with the
## option off (the default) it draws nothing and gameplay is untouched. The
## clock is the widget's own accumulated process delta; no gameplay RNG or
## timing is involved. It is input-transparent and disconnects on exit so
## freeing it leaves no EventBus connection behind.

## Caption text comes from the shared StringTable. The keys live here because
## the caption widget owns its copy; there are no separate locale JSON files in
## this project, so the default locale is the only table to extend.
const STRINGS := {
	"meta.captions": "Captions for sound cues",
	"caption.boss": "[ALARM] Boss approaching",
	"caption.hit": "[HIT] Ship destroyed",
	"caption.power_up": "[CHIME] Power-up",
	"caption.bomb": "[BOOM] Bomb deployed",
	"caption.sector_clear": "[CLEAR] Sector clear",
}

const FONT_SIZE := 20
const PLATE_HEIGHT := 34.0
const PLATE_PADDING_X := 18.0
const MAX_PLATE_WIDTH := 680.0
## Plate sits between the typing ticker (bottom y 598) and the power bar
## (top y 650): the plate occupies y 606-640.
const BOTTOM_MARGIN := 80.0
const CORNER_RADIUS := 8
const PLATE_BG := Color(0.01, 0.01, 0.02, 0.82)
const TEXT_COLOR := Color.WHITE

const BOSS_PRIORITY := 10
const PLAYER_PRIORITY := 8
const SECTOR_PRIORITY := 5
const PICKUP_PRIORITY := 3
const BOMB_PRIORITY := 2

static var _strings_installed := false

var _queue := CaptionQueue.new()
var _clock := 0.0
var _drawn_key := ""
var _bomb_charges := -1
var _was_on := false
var _plate := StyleBoxFlat.new()


func _init() -> void:
	install_strings()
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_plate.bg_color = PLATE_BG
	_plate.set_corner_radius_all(CORNER_RADIUS)


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if not EventBus.boss_warning.is_connected(_on_boss_warning):
		EventBus.boss_warning.connect(_on_boss_warning)
	if not EventBus.boss_spawned.is_connected(_on_boss_spawned):
		EventBus.boss_spawned.connect(_on_boss_spawned)
	if not EventBus.player_died.is_connected(_on_player_died):
		EventBus.player_died.connect(_on_player_died)
	if not EventBus.pickup_collected.is_connected(_on_pickup_collected):
		EventBus.pickup_collected.connect(_on_pickup_collected)
	if not EventBus.ability_charges_changed.is_connected(_on_ability_charges_changed):
		EventBus.ability_charges_changed.connect(_on_ability_charges_changed)
	if not EventBus.sector_cleared.is_connected(_on_sector_cleared):
		EventBus.sector_cleared.connect(_on_sector_cleared)
	if not EventBus.run_started.is_connected(_on_run_started):
		EventBus.run_started.connect(_on_run_started)


func _exit_tree() -> void:
	if EventBus.boss_warning.is_connected(_on_boss_warning):
		EventBus.boss_warning.disconnect(_on_boss_warning)
	if EventBus.boss_spawned.is_connected(_on_boss_spawned):
		EventBus.boss_spawned.disconnect(_on_boss_spawned)
	if EventBus.player_died.is_connected(_on_player_died):
		EventBus.player_died.disconnect(_on_player_died)
	if EventBus.pickup_collected.is_connected(_on_pickup_collected):
		EventBus.pickup_collected.disconnect(_on_pickup_collected)
	if EventBus.ability_charges_changed.is_connected(_on_ability_charges_changed):
		EventBus.ability_charges_changed.disconnect(_on_ability_charges_changed)
	if EventBus.sector_cleared.is_connected(_on_sector_cleared):
		EventBus.sector_cleared.disconnect(_on_sector_cleared)
	if EventBus.run_started.is_connected(_on_run_started):
		EventBus.run_started.disconnect(_on_run_started)


## Adds this widget's keys to the shared table once. Safe to call repeatedly.
static func install_strings() -> void:
	if _strings_installed:
		return
	MetaShell.strings().add_locale(StringTable.DEFAULT_LOCALE, STRINGS)
	_strings_installed = true


static func loc_key(key: String) -> String:
	install_strings()
	return MetaShell.loc_key(key)


## Resolved text of the caption showing right now, or "" when nothing shows.
func caption_text() -> String:
	var key := _current_key()
	return "" if key == "" else loc_key(key)


## The raw loc key of the current caption, for tests and diagnostics.
func caption_key() -> String:
	return _current_key()


## True only when the option is on and a caption is actually showing.
func draws_caption() -> bool:
	return AccessibilityOptions.captions_on() and _current_key() != ""


func clear() -> void:
	_queue.clear()
	_drawn_key = ""
	queue_redraw()


func _process(delta: float) -> void:
	if not AccessibilityOptions.captions_on():
		if _was_on:
			_queue.clear()
			_drawn_key = ""
			_was_on = false
			queue_redraw()
		return
	_was_on = true
	_clock += delta
	_queue.tick(_clock)
	var key := _current_key()
	if key != _drawn_key:
		_drawn_key = key
		queue_redraw()


func _draw() -> void:
	if not draws_caption():
		return
	var text := caption_text()
	if text == "":
		return
	var font := ThemeDB.fallback_font
	var text_size := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE)
	var view := size
	if view.x <= 0.0 or view.y <= 0.0:
		view = get_viewport_rect().size
	var rect := plate_rect(view, text_size.x)
	draw_style_box(_plate, rect)
	var baseline := rect.position.y + (PLATE_HEIGHT + font.get_ascent(FONT_SIZE) - font.get_descent(FONT_SIZE)) * 0.5
	draw_string(font, Vector2(rect.position.x, baseline), text, HORIZONTAL_ALIGNMENT_CENTER, rect.size.x,
		FONT_SIZE, TEXT_COLOR)


static func plate_rect(view: Vector2, text_width: float) -> Rect2:
	var width := minf(MAX_PLATE_WIDTH, text_width + PLATE_PADDING_X * 2.0)
	return Rect2((view.x - width) * 0.5, view.y - BOTTOM_MARGIN - PLATE_HEIGHT, width, PLATE_HEIGHT)


func _current_key() -> String:
	return String(_queue.current(_clock).get("text_key", ""))


func _push(key: String, priority: int, speaker: String = "") -> void:
	if not AccessibilityOptions.captions_on():
		return
	_queue.push(key, priority, speaker)
	queue_redraw()


func _on_boss_warning(_boss_name: String) -> void:
	_push("caption.boss", BOSS_PRIORITY, "alarm")


func _on_boss_spawned(_boss_name: String) -> void:
	_push("caption.boss", BOSS_PRIORITY, "alarm")


func _on_player_died(_position: Vector2, _lives_left: int) -> void:
	_push("caption.hit", PLAYER_PRIORITY, "ship")


func _on_pickup_collected(_pickup_id: StringName, _position: Vector2) -> void:
	_push("caption.power_up", PICKUP_PRIORITY, "chime")


func _on_ability_charges_changed(_dash_charges: int, bomb_charges: int) -> void:
	var spent := _bomb_charges >= 0 and bomb_charges < _bomb_charges
	_bomb_charges = bomb_charges
	if spent:
		_push("caption.bomb", BOMB_PRIORITY, "boom")


func _on_sector_cleared(_sector_index: int) -> void:
	_push("caption.sector_clear", SECTOR_PRIORITY, "clear")


## A new run refills the bomb rack; without this the refill would look like a
## spent bomb and caption a cue that never happened.
func _on_run_started(_run_seed: int) -> void:
	_bomb_charges = -1
