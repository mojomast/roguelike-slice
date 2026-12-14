class_name RumbleDriver
extends Node
## Output-only gamepad rumble. It listens to gameplay facts on the EventBus,
## asks RumblePlanner for the current motor strengths and forwards them to the
## first connected pad. Nothing here reads or changes gameplay state, so
## headless runs and keyboard-only sessions behave exactly as before.

## Motor strengths are refreshed every frame; Godot drops a vibration that is
## not refreshed, so this stays below one frame at 60 Hz.
const VIBRATION_DURATION_S := 0.1
## The power bar has no bomb slot today; a future layout may use this id.
const BOMB_SLOT_ID := &"bomb"
const HIT_PRESET := &"hit"
const PICKUP_PRESET := &"pickup"
const BOMB_PRESET := &"bomb"
const BOSS_DEATH_PRESET := &"boss_death"

var _planner := RumblePlanner.new()
var _vibrating := false
var _active_pad := -1


func _ready() -> void:
	EventBus.shield_hit.connect(_on_shield_hit)
	EventBus.player_died.connect(_on_player_died)
	EventBus.pickup_collected.connect(_on_pickup_collected)
	EventBus.power_activated.connect(_on_power_activated)
	EventBus.boss_defeated.connect(_on_boss_defeated)


func _exit_tree() -> void:
	_disconnect(EventBus.shield_hit, _on_shield_hit)
	_disconnect(EventBus.player_died, _on_player_died)
	_disconnect(EventBus.pickup_collected, _on_pickup_collected)
	_disconnect(EventBus.power_activated, _on_power_activated)
	_disconnect(EventBus.boss_defeated, _on_boss_defeated)
	_stop()


func _process(_delta: float) -> void:
	var now_s := _now_s()
	var sample := _planner.sample(now_s)
	_planner.prune(now_s)
	var pads := Input.get_connected_joypads()
	if not should_vibrate(not pads.is_empty(), _motion_reduced()):
		_stop()
		return
	var weak := float(sample["weak"])
	var strong := float(sample["strong"])
	if weak <= 0.0 and strong <= 0.0:
		_stop()
		return
	_active_pad = pads[0]
	Input.start_joy_vibration(_active_pad, weak, strong, VIBRATION_DURATION_S)
	_vibrating = true


## Pure gate for the output path: both a pad and motion-safe settings are
## required. Kept static so tests can exercise it without an Input device.
static func should_vibrate(pads_connected: bool, reduced: bool) -> bool:
	return pads_connected and not reduced


## Current motor strengths, for tests and diagnostics.
func last_sample() -> Dictionary:
	return _planner.sample(_now_s())


## The planner this driver owns, for tests that inspect queued requests.
func planner() -> RumblePlanner:
	return _planner


func _on_shield_hit(_position: Vector2) -> void:
	_play(HIT_PRESET)


func _on_player_died(_position: Vector2, _lives_left: int) -> void:
	_play(HIT_PRESET)


func _on_pickup_collected(_pickup_id: StringName, _position: Vector2) -> void:
	_play(PICKUP_PRESET)


func _on_power_activated(slot_id: StringName, _level: int, _position: Vector2) -> void:
	if slot_id == BOMB_SLOT_ID:
		_play(BOMB_PRESET)


func _on_boss_defeated(_boss_name: String, _position: Vector2) -> void:
	_play(BOSS_DEATH_PRESET)


func _play(name: StringName) -> void:
	_planner.play_preset(_now_s(), name)


func _stop() -> void:
	if not _vibrating:
		return
	if _active_pad >= 0:
		Input.stop_joy_vibration(_active_pad)
	_active_pad = -1
	_vibrating = false


func _motion_reduced() -> bool:
	return Settings.reduced_motion() or AccessibilityOptions.flashes_reduced()


func _now_s() -> float:
	return float(Time.get_ticks_usec()) / 1_000_000.0


func _disconnect(sig: Signal, cb: Callable) -> void:
	if sig.is_connected(cb):
		sig.disconnect(cb)
