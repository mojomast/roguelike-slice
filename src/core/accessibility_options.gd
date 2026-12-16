class_name AccessibilityOptions
extends RefCounted
## Player accessibility options, kept separate from `Settings` so the visual
## and pacing aids can grow without touching the audio/video settings file.
##
## Autoload-free and headless-safe: build one, mutate it, and point save()/load()
## at a temp path in tests. Persists to `user://accessibility.cfg` through a
## ConfigFile and emits `changed` after any value changes (a load emits it once).
##
## Colour maths is static and pure so art and VFX code can call it without an
## instance: `AccessibilityOptions.remap_color(c, mode)`.

signal changed

const DEFAULT_PATH := "user://accessibility.cfg"
const SECTION := "accessibility"

const DEFAULT_COLORBLIND_MODE := 0
const DEFAULT_HIGH_CONTRAST_BULLETS := false
const DEFAULT_COMBAT_CLARITY := false
const DEFAULT_GAME_SPEED := 1.0
const DEFAULT_HOLD_TO_FIRE_TOGGLE := false
const DEFAULT_FLASH_REDUCTION := false
const DEFAULT_CAPTIONS := false
const DEFAULT_LARGE_HUD := false
## Dynamic difficulty reads kills, grazes and hits. Off by default so the
## authored stage timeline stays put; steady locks it off even when dynamic is on.
const DEFAULT_DYNAMIC_DIFFICULTY := false
const DEFAULT_STEADY_DIFFICULTY := false

const GAME_SPEED_MIN := 0.5
const GAME_SPEED_MAX := 1.0

## 0 none, 1 protanopia, 2 deuteranopia, 3 tritanopia.
enum ColorblindMode { NONE, PROTANOPIA, DEUTERANOPIA, TRITANOPIA }

## Machado, Oliveira & Fernandes (2009) full-severity simulation matrices in
## linear RGB. These model what the deficient eye receives.
const SIM_PROTANOPIA := [
	[0.152286, 1.052583, -0.204868],
	[0.114503, 0.786281, 0.099216],
	[-0.003882, -0.048116, 1.051998],
]
const SIM_DEUTERANOPIA := [
	[0.367322, 0.860646, -0.227968],
	[0.280085, 0.672501, 0.047413],
	[-0.011820, 0.042940, 0.968881],
]
const SIM_TRITANOPIA := [
	[1.255528, -0.076749, -0.178779],
	[-0.078411, 0.930809, 0.147602],
	[0.004733, 0.691367, 0.303900],
]

## Daltonization: push the signal lost by simulation onto an axis the viewer
## still sees (blue-yellow for red-green deficiencies, red-green for tritanopia).
const SHIFT_RED_GREEN := [
	[0.0, 0.0, 0.0],
	[0.5, 0.0, 0.0],
	[0.5, 0.0, 0.0],
]
const SHIFT_BLUE := [
	[0.0, 0.0, 0.5],
	[0.0, 0.0, 0.5],
	[0.0, 0.0, 0.0],
]
## How much of the lost signal is restored. 1.0 is the max boost.
const DALTONIZE_STRENGTH := 0.7

## High-contrast bullets lift HSV value to at least this (hue and saturation kept).
const CONTRAST_BULLET_MIN_VALUE := 0.9

## The menu shell's live copy, so HUD and flashes can read it without a node path.
static var live: AccessibilityOptions = null

var _loading := false

var colorblind_mode: int = DEFAULT_COLORBLIND_MODE:
	set(value):
		var next := clampi(value, ColorblindMode.NONE, ColorblindMode.TRITANOPIA)
		if colorblind_mode == next:
			return
		colorblind_mode = next
		_mark_changed()

## Keep background and friendly fire subdued even during sparse patterns.
var combat_clarity: bool = DEFAULT_COMBAT_CLARITY:
	set(value):
		if combat_clarity == value:
			return
		combat_clarity = value
		_mark_changed()

var high_contrast_bullets: bool = DEFAULT_HIGH_CONTRAST_BULLETS:
	set(value):
		if high_contrast_bullets == value:
			return
		high_contrast_bullets = value
		_mark_changed()

## Gameplay speed multiplier; clamped to GAME_SPEED_MIN..GAME_SPEED_MAX.
var game_speed: float = DEFAULT_GAME_SPEED:
	set(value):
		var next := clampf(value, GAME_SPEED_MIN, GAME_SPEED_MAX)
		if is_equal_approx(game_speed, next):
			return
		game_speed = next
		_mark_changed()

## When true, fire is a toggle instead of a hold.
var hold_to_fire_toggle: bool = DEFAULT_HOLD_TO_FIRE_TOGGLE:
	set(value):
		if hold_to_fire_toggle == value:
			return
		hold_to_fire_toggle = value
		_mark_changed()

## Damp screen flashes and strobing for photosensitivity.
var flash_reduction: bool = DEFAULT_FLASH_REDUCTION:
	set(value):
		if flash_reduction == value:
			return
		flash_reduction = value
		_mark_changed()

## Subtitle captions for important sound and boss cues. Off by default so the
## game looks exactly as before for players who do not need them.
var captions: bool = DEFAULT_CAPTIONS:
	set(value):
		if captions == value:
			return
		captions = value
		_mark_changed()

## Bigger HUD text and meters.
var large_hud: bool = DEFAULT_LARGE_HUD:
	set(value):
		if large_hud == value:
			return
		large_hud = value
		_mark_changed()

## When true, DifficultyDirector scales spawns, bullet speed and drops.
var dynamic_difficulty: bool = DEFAULT_DYNAMIC_DIFFICULTY:
	set(value):
		if dynamic_difficulty == value:
			return
		dynamic_difficulty = value
		_mark_changed()

## Accessibility lock. Forces identity multipliers even when dynamic is on.
var steady_difficulty: bool = DEFAULT_STEADY_DIFFICULTY:
	set(value):
		if steady_difficulty == value:
			return
		steady_difficulty = value
		_mark_changed()


## Maps a colour through the requested deficiency simulation, then restores
## some of the lost signal through daltonization. Alpha is always preserved.
static func remap_color(c: Color, mode: int) -> Color:
	var sim_matrix: Array = _simulation_matrix(mode)
	if sim_matrix.is_empty():
		return c
	var simulated := _apply(sim_matrix, c)
	var shift_matrix: Array = _error_shift_matrix(mode)
	var lost := Color(c.r - simulated.x, c.g - simulated.y, c.b - simulated.z)
	var shifted := _apply(shift_matrix, lost)
	var out := simulated + shifted * DALTONIZE_STRENGTH
	return Color(
		clampf(out.x, 0.0, 1.0),
		clampf(out.y, 0.0, 1.0),
		clampf(out.z, 0.0, 1.0),
		c.a)


## Pushes a bullet colour towards high luminance while keeping its hue, so
## player and enemy shots stay distinct for low-contrast or colourblind players.
static func contrast_bullet_color(c: Color, enabled: bool) -> Color:
	if not enabled:
		return c
	var value := maxf(c.v, CONTRAST_BULLET_MIN_VALUE)
	return Color.from_hsv(c.h, c.s, value, c.a)


static func _simulation_matrix(mode: int) -> Array:
	match mode:
		ColorblindMode.PROTANOPIA:
			return SIM_PROTANOPIA
		ColorblindMode.DEUTERANOPIA:
			return SIM_DEUTERANOPIA
		ColorblindMode.TRITANOPIA:
			return SIM_TRITANOPIA
		_:
			return []


static func _error_shift_matrix(mode: int) -> Array:
	match mode:
		ColorblindMode.PROTANOPIA, ColorblindMode.DEUTERANOPIA:
			return SHIFT_RED_GREEN
		ColorblindMode.TRITANOPIA:
			return SHIFT_BLUE
		_:
			return []


## 3x3 matrix times an RGB triple.
static func _apply(m: Array, c: Color) -> Vector3:
	var r: float = float(m[0][0]) * c.r + float(m[0][1]) * c.g + float(m[0][2]) * c.b
	var g: float = float(m[1][0]) * c.r + float(m[1][1]) * c.g + float(m[1][2]) * c.b
	var b: float = float(m[2][0]) * c.r + float(m[2][1]) * c.g + float(m[2][2]) * c.b
	return Vector3(r, g, b)


## Writes the current values to `p_path`. Tests pass a temp path so the
## player's real file is untouched.
func save(p_path: String = DEFAULT_PATH) -> Error:
	var cfg := ConfigFile.new()
	cfg.set_value(SECTION, "colorblind_mode", colorblind_mode)
	cfg.set_value(SECTION, "high_contrast_bullets", high_contrast_bullets)
	if combat_clarity:
		cfg.set_value(SECTION, "combat_clarity", true)
	cfg.set_value(SECTION, "game_speed", game_speed)
	cfg.set_value(SECTION, "hold_to_fire_toggle", hold_to_fire_toggle)
	cfg.set_value(SECTION, "flash_reduction", flash_reduction)
	# Only write the captions key when it is on, so an old file's key set (and
	# anyone pinning it) stays exactly as before while captions default off.
	if captions:
		cfg.set_value(SECTION, "captions", captions)
	cfg.set_value(SECTION, "large_hud", large_hud)
	cfg.set_value(SECTION, "dynamic_difficulty", dynamic_difficulty)
	cfg.set_value(SECTION, "steady_difficulty", steady_difficulty)
	return cfg.save(p_path)


## Reads `p_path`. Missing or unreadable files return the ConfigFile error and
## leave the in-memory values untouched.
func load(p_path: String = DEFAULT_PATH) -> Error:
	var cfg := ConfigFile.new()
	var err := cfg.load(p_path)
	if err != OK:
		return err
	_loading = true
	colorblind_mode = int(cfg.get_value(SECTION, "colorblind_mode", DEFAULT_COLORBLIND_MODE))
	high_contrast_bullets = bool(cfg.get_value(SECTION, "high_contrast_bullets", DEFAULT_HIGH_CONTRAST_BULLETS))
	combat_clarity = bool(cfg.get_value(SECTION, "combat_clarity", DEFAULT_COMBAT_CLARITY))
	game_speed = float(cfg.get_value(SECTION, "game_speed", DEFAULT_GAME_SPEED))
	hold_to_fire_toggle = bool(cfg.get_value(SECTION, "hold_to_fire_toggle", DEFAULT_HOLD_TO_FIRE_TOGGLE))
	flash_reduction = bool(cfg.get_value(SECTION, "flash_reduction", DEFAULT_FLASH_REDUCTION))
	captions = bool(cfg.get_value(SECTION, "captions", DEFAULT_CAPTIONS))
	large_hud = bool(cfg.get_value(SECTION, "large_hud", DEFAULT_LARGE_HUD))
	dynamic_difficulty = bool(cfg.get_value(SECTION, "dynamic_difficulty", DEFAULT_DYNAMIC_DIFFICULTY))
	steady_difficulty = bool(cfg.get_value(SECTION, "steady_difficulty", DEFAULT_STEADY_DIFFICULTY))
	_loading = false
	changed.emit()
	return OK


static func clarity_on() -> bool:
	return live != null and live.combat_clarity


static func flashes_reduced() -> bool:
	return live != null and live.flash_reduction


static func fire_is_toggle() -> bool:
	return live != null and live.hold_to_fire_toggle


static func captions_on() -> bool:
	return live != null and live.captions


func _mark_changed() -> void:
	if not _loading:
		changed.emit()
