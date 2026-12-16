class_name Settings
extends RefCounted
## Player settings. Autoload-free and testable: reach the shared copy through
## `Settings.instance()`, or build a fresh one and point `path` at a temp file.
## Persists to `user://settings.cfg` as a ConfigFile and emits `changed` after
## any value changes.
##
## GDScript keeps functions and fields in one namespace, so the persisted
## boolean is `reduced_motion_enabled`; every other system reads it through the
## `Settings.reduced_motion()` static helper.

signal changed

const PATH := "user://settings.cfg"
const SECTION := "settings"
## MusicDirector plays on this bus (it creates it when the layout lacks one).
const MUSIC_BUS := &"Music"
## AudioDirector creates the SFX bus at runtime (SfxMix); skip silently when absent.
const SFX_BUS := &"SFX"
const MASTER_BUS := &"Master"

const DEFAULT_MASTER_VOLUME := 1.0
const DEFAULT_SFX_VOLUME := 1.0
const DEFAULT_MUSIC_VOLUME := 0.8
const DEFAULT_SCREEN_SHAKE := 1.0
const DEFAULT_REDUCED_MOTION := false
const DEFAULT_CRT := false
const DEFAULT_AUTO_FIRE := true
## 0 off, 1 low, 2 medium, 3 high (the shipped default).
const DEFAULT_GORE_INTENSITY := 3
const GORE_MAX := 3

## Run difficulty, separate from typing difficulty and from Pew Pressure.
## 0 story, 1 easy, 2 normal (the shipped default), 3 hard.
## See DifficultyLevel. NORMAL leaves gameplay untouched.
const DEFAULT_DIFFICULTY := 2
const DIFFICULTY_MAX := 3

## Typing mode is a separate difficulty ladder from Pew Pressure:
## 0 super easy, 1 easy, 2 medium, 3 hard (the shipped default).
const DEFAULT_TYPING_DIFFICULTY := 2
const TYPING_DIFFICULTY_MAX := 3
const DEFAULT_TYPING_SEGMENTS := true
const DEFAULT_TYPING_SPEED := 1.0
const DEFAULT_TYPING_TEXT_SCALE := 1.0

static var _instance: Settings = null

var _loading := false

## ConfigFile path. Tests override this so the player's file is untouched.
var path: String = PATH

var master_volume: float = DEFAULT_MASTER_VOLUME:
	set(value):
		var next := clampf(value, 0.0, 1.0)
		if is_equal_approx(master_volume, next):
			return
		master_volume = next
		_mark_changed()

var sfx_volume: float = DEFAULT_SFX_VOLUME:
	set(value):
		var next := clampf(value, 0.0, 1.0)
		if is_equal_approx(sfx_volume, next):
			return
		sfx_volume = next
		_mark_changed()

var music_volume: float = DEFAULT_MUSIC_VOLUME:
	set(value):
		var next := clampf(value, 0.0, 1.0)
		if is_equal_approx(music_volume, next):
			return
		music_volume = next
		_mark_changed()

## 0..1. The pause menu shows it as 0-100%.
var screen_shake: float = DEFAULT_SCREEN_SHAKE:
	set(value):
		var next := clampf(value, 0.0, 1.0)
		if is_equal_approx(screen_shake, next):
			return
		screen_shake = next
		_mark_changed()

## No flashes, no zoom punch, no chroma when true.
var reduced_motion_enabled: bool = DEFAULT_REDUCED_MOTION:
	set(value):
		if reduced_motion_enabled == value:
			return
		reduced_motion_enabled = value
		_mark_changed()

var crt: bool = DEFAULT_CRT:
	set(value):
		if crt == value:
			return
		crt = value
		_mark_changed()

var auto_fire: bool = DEFAULT_AUTO_FIRE:
	set(value):
		if auto_fire == value:
			return
		auto_fire = value
		_mark_changed()

## Gore amount: 0 off, 1 low, 2 medium, 3 high. Gore also requires the active
## level's VfxTintProfile to carry the &"blood" colour role (see GoreSystem).
var gore_intensity: int = DEFAULT_GORE_INTENSITY:
	set(value):
		var next := clampi(value, 0, GORE_MAX)
		if gore_intensity == next:
			return
		gore_intensity = next
		_mark_changed()

## Run difficulty: 0 story, 1 easy, 2 normal, 3 hard.
var difficulty: int = DEFAULT_DIFFICULTY:
	set(value):
		var next := clampi(value, 0, DIFFICULTY_MAX)
		if difficulty == next:
			return
		difficulty = next
		_mark_changed()

## Typing-mode difficulty: 0 super easy through 3 hard.
var typing_difficulty: int = DEFAULT_TYPING_DIFFICULTY:
	set(value):
		var next := clampi(value, 0, TYPING_DIFFICULTY_MAX)
		if typing_difficulty == next:
			return
		typing_difficulty = next
		_mark_changed()

## When true, levels and boss fights include typing segments.
var typing_segments_enabled: bool = DEFAULT_TYPING_SEGMENTS:
	set(value):
		if typing_segments_enabled == value:
			return
		typing_segments_enabled = value
		_mark_changed()

## Target approach speed multiplier for typing segments (0.5x..1.5x).
var typing_speed_scale: float = DEFAULT_TYPING_SPEED:
	set(value):
		var next := clampf(value, 0.5, 1.5)
		if is_equal_approx(typing_speed_scale, next):
			return
		typing_speed_scale = next
		_mark_changed()

## On-screen typing text size multiplier (1.0x..1.5x).
var typing_text_scale: float = DEFAULT_TYPING_TEXT_SCALE:
	set(value):
		var next := clampf(value, 1.0, 1.5)
		if is_equal_approx(typing_text_scale, next):
			return
		typing_text_scale = next
		_mark_changed()

## The shared instance. Loads the persisted file on first use; a missing file
## simply leaves the defaults in place.
static func instance() -> Settings:
	if _instance == null:
		_instance = Settings.new()
		_instance.load()
	return _instance


## Reduced-motion reader for VFX systems (no autoload lookup needed).
static func reduced_motion() -> bool:
	return instance().reduced_motion_enabled


## Shake multiplier in 0..1 for camera systems.
static func shake_scale() -> float:
	return instance().screen_shake


func save() -> Error:
	var cfg := ConfigFile.new()
	cfg.set_value(SECTION, "master_volume", master_volume)
	cfg.set_value(SECTION, "sfx_volume", sfx_volume)
	cfg.set_value(SECTION, "music_volume", music_volume)
	cfg.set_value(SECTION, "screen_shake", screen_shake)
	cfg.set_value(SECTION, "reduced_motion", reduced_motion_enabled)
	cfg.set_value(SECTION, "crt", crt)
	cfg.set_value(SECTION, "auto_fire", auto_fire)
	cfg.set_value(SECTION, "gore_intensity", gore_intensity)
	cfg.set_value(SECTION, "difficulty", difficulty)
	cfg.set_value(SECTION, "typing_difficulty", typing_difficulty)
	cfg.set_value(SECTION, "typing_segments", typing_segments_enabled)
	cfg.set_value(SECTION, "typing_speed", typing_speed_scale)
	cfg.set_value(SECTION, "typing_text_scale", typing_text_scale)
	return cfg.save(path)


## Returns ERR_FILE_NOT_FOUND (or the ConfigFile error) when there is nothing
## to load; the in-memory values are left untouched in that case.
func load() -> Error:
	var cfg := ConfigFile.new()
	var err := cfg.load(path)
	if err != OK:
		return err
	_loading = true
	master_volume = float(cfg.get_value(SECTION, "master_volume", DEFAULT_MASTER_VOLUME))
	sfx_volume = float(cfg.get_value(SECTION, "sfx_volume", DEFAULT_SFX_VOLUME))
	music_volume = float(cfg.get_value(SECTION, "music_volume", DEFAULT_MUSIC_VOLUME))
	screen_shake = float(cfg.get_value(SECTION, "screen_shake", DEFAULT_SCREEN_SHAKE))
	reduced_motion_enabled = bool(cfg.get_value(SECTION, "reduced_motion", DEFAULT_REDUCED_MOTION))
	crt = bool(cfg.get_value(SECTION, "crt", DEFAULT_CRT))
	auto_fire = bool(cfg.get_value(SECTION, "auto_fire", DEFAULT_AUTO_FIRE))
	gore_intensity = int(cfg.get_value(SECTION, "gore_intensity", DEFAULT_GORE_INTENSITY))
	difficulty = int(cfg.get_value(SECTION, "difficulty", DEFAULT_DIFFICULTY))
	typing_difficulty = int(cfg.get_value(SECTION, "typing_difficulty", DEFAULT_TYPING_DIFFICULTY))
	typing_segments_enabled = bool(cfg.get_value(SECTION, "typing_segments", DEFAULT_TYPING_SEGMENTS))
	typing_speed_scale = float(cfg.get_value(SECTION, "typing_speed", DEFAULT_TYPING_SPEED))
	typing_text_scale = float(cfg.get_value(SECTION, "typing_text_scale", DEFAULT_TYPING_TEXT_SCALE))
	_loading = false
	apply_audio()
	changed.emit()
	return OK


## Applies the three volume sliders to their buses. Missing buses (SFX and Music
## before their directors create them) are skipped, never an error.
func apply_audio() -> void:
	_apply_bus_volume(MASTER_BUS, master_volume)
	_apply_bus_volume(SFX_BUS, sfx_volume)
	_apply_bus_volume(MUSIC_BUS, music_volume)


func _apply_bus_volume(bus_name: StringName, linear: float) -> void:
	var idx := AudioServer.get_bus_index(bus_name)
	if idx < 0:
		return
	var value := clampf(linear, 0.0, 1.0)
	if value <= 0.0:
		AudioServer.set_bus_mute(idx, true)
	else:
		AudioServer.set_bus_mute(idx, false)
		if bus_name == MUSIC_BUS:
			MusicGain.set_base_db(linear_to_db(value))
		else:
			AudioServer.set_bus_volume_db(idx, linear_to_db(value))


func _mark_changed() -> void:
	if not _loading:
		changed.emit()
