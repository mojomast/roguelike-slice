class_name RunOptions
extends RefCounted
## Opt-in run options chosen on the title screen: the Pew Pressure level (a
## cumulative ladder of hostile rule patches from data/pressure/) and the
## Daily Run (a date-derived seed plus one free upgrade, the "daily gift").
## Pure helpers; RunController owns the live instance. See docs/META.md.

const PRESSURE_DIR := "res://data/pressure"
const MAX_PRESSURE := 8
const MODE_NORMAL := "normal"
const MODE_DAILY := "daily"
const MODE_TYPING := "typing"
## Side-channel used by the title panel because the original two-argument
## run_options_changed signal is a frozen shared contract. It carries only
## whether Type Pew is enabled; pressure and daily still use the old signal.
const TYPE_PEW_OPTIONS_SIGNAL := &"type_pew_options_changed"
## Daily seeds stay within the title's 9-digit seed field.
const DAILY_SEED_RANGE := 1000000000
const FNV_OFFSET := 0x811C9DC5
const FNV_PRIME := 0x01000193

static var _pressure_defs: Array[UpgradeDef] = []

var pressure := 0
var daily := false
var typing := false


func _init(p_pressure: int = 0, p_daily: bool = false, p_typing: bool = false) -> void:
	pressure = clampi(p_pressure, 0, MAX_PRESSURE)
	typing = p_typing
	daily = p_daily and not typing


## The pressure a run actually uses: the Daily Run and Type Pew are always
## played at pressure 0 so everyone races the same rules.
func effective_pressure() -> int:
	return 0 if is_daily() or typing else pressure


## Type Pew wins when both mode flags are set (the CLI can pass both).
func is_daily() -> bool:
	return daily and not typing


func mode() -> String:
	return mode_for(effective_pressure(), is_daily(), typing)


static func mode_for(p_pressure: int, p_daily: bool, p_typing: bool = false) -> String:
	if p_typing:
		return MODE_TYPING
	if p_daily:
		return MODE_DAILY
	return "pressure_%d" % p_pressure if p_pressure > 0 else MODE_NORMAL


## "Normal", "Pressure 3", "Daily 2026-12-12" or "Type Pew" for screens.
static func mode_label(p_pressure: int, p_daily: bool, date: String = "", p_typing: bool = false) -> String:
	if p_typing:
		return "Type Pew"
	if p_daily:
		return "Daily %s" % pretty_date(date) if date != "" else "Daily"
	return "Pressure %d" % p_pressure if p_pressure > 0 else "Normal"


func label(date: String = "") -> String:
	return mode_label(effective_pressure(), is_daily(), date, typing)


# --- Pew Pressure ----------------------------------------------------------

## Every pressure condition, level 1 first (files are named p<N>_<id>.tres).
static func pressure_defs() -> Array[UpgradeDef]:
	if _pressure_defs.is_empty():
		for res in ResourceDirectory.load_all(PRESSURE_DIR):
			if res is UpgradeDef:
				_pressure_defs.append(res as UpgradeDef)
	return _pressure_defs


## Conditions 1..level, applied cumulatively. Level 0 is empty.
static func conditions(level: int) -> Array[UpgradeDef]:
	var out: Array[UpgradeDef] = []
	var defs := pressure_defs()
	for k in mini(clampi(level, 0, MAX_PRESSURE), defs.size()):
		out.append(defs[k])
	return out


## Product of every active condition's score_mult (they multiply).
static func score_factor(level: int) -> float:
	var f := 1.0
	for def in conditions(level):
		f *= float(def.effects.get("score_mult", 1.0))
	return f


static func score_bonus_percent(level: int) -> int:
	return int(round((score_factor(level) - 1.0) * 100.0))


## Highest level the player may pick: one above their best clear.
static func max_selectable(highest_cleared: int) -> int:
	return clampi(highest_cleared + 1, 0, MAX_PRESSURE)


# --- Daily Run ---------------------------------------------------------------

## Today's local date as YYYYMMDD.
static func today() -> String:
	var d := Time.get_date_dict_from_system()
	return "%04d%02d%02d" % [int(d.get("year", 2000)), int(d.get("month", 1)), int(d.get("day", 1))]


static func pretty_date(date: String) -> String:
	if date.length() != 8:
		return date
	return "%s-%s-%s" % [date.substr(0, 4), date.substr(4, 2), date.substr(6, 2)]


## 32-bit FNV-1a over the UTF-8 bytes. Stable across engine versions and
## platforms, unlike String.hash().
static func fnv1a(text: String) -> int:
	var h := FNV_OFFSET
	for byte in text.to_utf8_buffer():
		h = ((h ^ byte) * FNV_PRIME) & 0xFFFFFFFF
	return h


static func daily_seed(date: String) -> int:
	return fnv1a("spp2-daily:" + date) % DAILY_SEED_RANGE


## One upgrade from the registry, picked by the date's seed. Sorted by id so
## file order never changes the gift.
static func daily_gift(registry: UpgradeRegistry, date: String) -> UpgradeDef:
	if registry == null or registry.size() == 0:
		return null
	var pool: Array = registry.all()
	pool.sort_custom(func(a: UpgradeDef, b: UpgradeDef) -> bool: return String(a.id) < String(b.id))
	var rng := SeededRng.new(SeededRng.derive(daily_seed(date), "daily_gift"))
	return rng.pick(pool) as UpgradeDef
